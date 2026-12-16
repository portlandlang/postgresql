# frozen_string_literal: true

require 'openssl'

module PostgreSQL
  # The tls-server-end-point channel binding data (RFC 5929, section 4.1):
  # the hash of the server's certificate, with the hash its signature uses.
  # MD5 and SHA-1 are replaced with SHA-256.
  #
  # It's TLS data, so it comes from openssl, like TLS itself, not from
  # PostgreSQL.crypto.
  class TLSServerEndPoint
    # The digests by the names in signature algorithms.
    DIGESTS = {
      'md5' => 'SHA256',
      'sha1' => 'SHA256',
      'sha224' => 'SHA224',
      'sha256' => 'SHA256',
      'sha384' => 'SHA384',
      'sha512' => 'SHA512'
    }.freeze

    def initialize(certificate)
      @certificate = certificate
    end

    def data = OpenSSL::Digest.digest(digest, @certificate.to_der)

    private

    # From the signature algorithm's name, e.g. sha256WithRSAEncryption or
    # ecdsa-with-SHA384. As in libpq, there's none for algorithms without a
    # separate hash, like Ed25519.
    def digest
      algorithm = @certificate.signature_algorithm
      name = algorithm.downcase[/md5|sha\d+/]
      DIGESTS.fetch(name) { raise SSLError, "could not find digest for NID #{algorithm}" }
    end
  end
end
