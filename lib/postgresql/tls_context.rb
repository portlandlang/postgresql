# frozen_string_literal: true

require 'openssl'

module PostgreSQL
  # The OpenSSL context a TLS connection starts with, from the settings:
  # TLS 1.2 or newer, libpq's ALPN protocol, and the roots to check the
  # server's certificate with.
  class TLSContext
    # The ALPN protocol libpq 17+ asks for. The server checks it when a client
    # sends one.
    ALPN_PROTOCOL = 'postgresql'

    attr_reader :settings

    def initialize(settings)
      @settings = settings
    end

    # With a store of trusted roots, the server's certificate must chain to
    # one of them; without, any certificate will do. The client certificate
    # goes too, if there is one.
    def build
      context = OpenSSL::SSL::SSLContext.new
      context.min_version = OpenSSL::SSL::TLS1_2_VERSION
      context.alpn_protocols = [ALPN_PROTOCOL]
      context.cert_store = root_store
      context.verify_mode = context.cert_store ? OpenSSL::SSL::VERIFY_PEER : OpenSSL::SSL::VERIFY_NONE
      add_client_certificate(context) if File.exist?(settings.sslcert)
      context
    end

    private

    # The file's first certificate is the client's; any others are the chain
    # to its authority.
    def add_client_certificate(context)
      certificate, *chain = OpenSSL::X509::Certificate.load_file(settings.sslcert)
      context.add_certificate(certificate, client_key, chain)
    end

    def client_key
      path = settings.sslkey
      raise failure("certificate present, but not private key file #{path.inspect}") unless File.exist?(path)

      check_key_permissions(path)
      OpenSSL::PKey.read(File.read(path))
    end

    # As in libpq: a key file we own must be readable by us only; one root
    # owns, by root and its group only. Others aren't checked.
    def check_key_permissions(path)
      stat = File.stat(path)
      open_to_others = (stat.uid == Process.euid && stat.mode.anybits?(0o077)) ||
                       (stat.uid.zero? && stat.mode.anybits?(0o037))
      return unless open_to_others

      raise failure("private key file #{path.inspect} has group or world access; file must have permissions " \
                    'u=rw (0600) or less if owned by the current user, or permissions u=rw,g=r (0640) or less ' \
                    'if owned by root')
    end

    def failure(reason) = ConnectionError.new("connection to #{settings.address} failed: #{reason}")

    # libpq's words, when there's no file to verify with.
    def missing_root_certificate
      failure("root certificate file #{settings.sslrootcert.inspect} does not exist\n" \
              "Either provide the file, use the system's trusted roots with sslrootcert=system, " \
              'or change sslmode to disable server certificate verification.')
    end

    # As in libpq: the system's roots for sslrootcert=system, or the file's,
    # if it exists. Without the file, the verifying modes fail, and the others
    # carry on without checking.
    def root_store
      return OpenSSL::X509::Store.new.tap(&:set_default_paths) if system_roots?
      return OpenSSL::X509::Store.new.add_file(settings.sslrootcert) if File.exist?(settings.sslrootcert)
      raise missing_root_certificate if settings.sslmode.start_with?('verify-')

      nil
    end

    def system_roots? = settings.sslrootcert == ConnectionSettings::SYSTEM_ROOTS
  end
end
