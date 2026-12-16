# frozen_string_literal: true

require 'openssl'

# Certificates for a ThrowawayServer's TLS, made fresh in its directory: a
# certificate authority, a server certificate signed by it for 127.0.0.1 only
# (so connecting to localhost gets a name mismatch), and a client certificate
# for the client_user role.
#
# There's an unrelated authority too, which signed none of them.
class Certificates
  LIFETIME = 24 * 60 * 60

  attr_reader :client_user, :directory

  def initialize(directory, client_user:)
    @client_user = client_user
    @directory = directory
  end

  def authority_path          = File.join(directory, 'root.crt')
  def client_certificate_path = File.join(directory, 'client.crt')
  def client_key_path         = File.join(directory, 'client.key')
  def server_certificate_path = File.join(directory, 'server.crt')
  def server_key_path         = File.join(directory, 'server.key')
  def unrelated_authority_path = File.join(directory, 'unrelated.crt')

  # The server's settings for serving TLS with these certificates, as
  # postgres -c options.
  def server_options
    [
      '-c ssl=on',
      "-c ssl_ca_file=#{authority_path}",
      "-c ssl_cert_file=#{server_certificate_path}",
      "-c ssl_key_file=#{server_key_path}"
    ]
  end

  def write
    authority_key = new_key
    authority = authority_certificate(authority_key)
    File.write(authority_path, authority.to_pem)
    write_server(authority:, authority_key:)
    write_client(authority:, authority_key:)
    File.write(unrelated_authority_path, authority_certificate(new_key).to_pem)
    self
  end

  private

  def authority_certificate(key)
    certificate = new_certificate(name: 'CN=postgresql gem test authority', key:, serial: 1)
    certificate.issuer = certificate.subject
    extensions = OpenSSL::X509::ExtensionFactory.new(certificate, certificate)
    certificate.add_extension(extensions.create_extension('basicConstraints', 'CA:TRUE', true))
    certificate.add_extension(extensions.create_extension('keyUsage', 'keyCertSign,cRLSign', true))
    certificate.sign(key, 'SHA256')
    certificate
  end

  # Named for its role, which the cert method in pg_hba.conf checks.
  def client_certificate(key, authority:, authority_key:)
    certificate = new_certificate(name: "CN=#{client_user}", key:, serial: 3)
    certificate.issuer = authority.subject
    certificate.sign(authority_key, 'SHA256')
    certificate
  end

  def new_certificate(name:, key:, serial:)
    certificate = OpenSSL::X509::Certificate.new
    certificate.version = 2
    certificate.serial = serial
    certificate.subject = OpenSSL::X509::Name.parse(name)
    certificate.public_key = key
    certificate.not_before = Time.now - 60
    certificate.not_after = Time.now + LIFETIME
    certificate
  end

  def new_key = OpenSSL::PKey::EC.generate('prime256v1')

  # For the address the server listens on.
  def server_certificate(key, authority:, authority_key:)
    certificate = new_certificate(name: 'CN=127.0.0.1', key:, serial: 2)
    certificate.issuer = authority.subject
    extensions = OpenSSL::X509::ExtensionFactory.new(authority, certificate)
    certificate.add_extension(extensions.create_extension('subjectAltName', 'IP:127.0.0.1'))
    certificate.sign(authority_key, 'SHA256')
    certificate
  end

  def write_client(authority:, authority_key:)
    key = new_key
    File.write(client_certificate_path, client_certificate(key, authority:, authority_key:).to_pem)
    write_key(key, client_key_path)
  end

  def write_server(authority:, authority_key:)
    key = new_key
    File.write(server_certificate_path, server_certificate(key, authority:, authority_key:).to_pem)
    write_key(key, server_key_path)
  end

  # Readable by its owner only, which PostgreSQL and libpq insist on.
  def write_key(key, path)
    File.write(path, key.to_pem)
    File.chmod(0o600, path)
  end
end
