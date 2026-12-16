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
    # one of them; without, any certificate will do.
    def build
      context = OpenSSL::SSL::SSLContext.new
      context.min_version = OpenSSL::SSL::TLS1_2_VERSION
      context.alpn_protocols = [ALPN_PROTOCOL]
      context.cert_store = root_store
      context.verify_mode = context.cert_store ? OpenSSL::SSL::VERIFY_PEER : OpenSSL::SSL::VERIFY_NONE
      context
    end

    private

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
