# frozen_string_literal: true

require 'openssl'

module PostgreSQL
  # Asks the server for TLS with an SSLRequest, as the settings' sslmode
  # says, and starts it if the server agrees. As in libpq, TLS is never tried
  # over a Unix socket.
  class TLSNegotiator
    # The ALPN protocol libpq 17+ asks for. The server checks it when a client
    # sends one.
    ALPN_PROTOCOL = 'postgresql'

    # The modes that fail rather than carry on unencrypted.
    REQUIRED_MODES = %w[require verify-ca verify-full].freeze

    attr_reader :settings

    def initialize(settings)
      @settings = settings
    end

    # Whether to send an SSLRequest before startup.
    def attempt? = !settings.unix_socket? && %w[disable allow].none?(settings.sslmode)

    # Returns the socket to carry on with: a TLS socket over socket, or
    # socket itself if the server won't do TLS and sslmode allows that.
    def negotiate(socket)
      socket.write(Protocol::Frontend::SSLRequest.new.encode)
      case response(socket)
      when 'S' then handshake(socket)
      when 'N' then unencrypted(socket)
      else raise ProtocolError, 'received invalid response to SSL negotiation'
      end
    end

    private

    # The certificate's names, from its subjectAltName (DNS names and IP
    # addresses), or its common name if it has none.
    def certificate_names(certificate)
      alternative = certificate.extensions.find { it.oid == 'subjectAltName' }
      return alternative.value.split(', ').map { it.split(':', 2).last } if alternative

      certificate.subject.to_a.filter_map { |name, value, _type| value if name == 'CN' }
    end

    # With a store of trusted roots, the server's certificate must chain to
    # one of them; without, any certificate will do.
    def context
      context = OpenSSL::SSL::SSLContext.new
      context.min_version = OpenSSL::SSL::TLS1_2_VERSION
      context.alpn_protocols = [ALPN_PROTOCOL]
      context.cert_store = root_store
      context.verify_mode = context.cert_store ? OpenSSL::SSL::VERIFY_PEER : OpenSSL::SSL::VERIFY_NONE
      context
    end

    def failure(reason) = ConnectionError.new("connection to #{settings.address} failed: #{reason}")

    def handshake(socket)
      tls = OpenSSL::SSL::SSLSocket.new(socket, context)
      tls.sync_close = true
      tls.connect
      verify_host_name(tls.peer_cert) if settings.sslmode == 'verify-full'
      tls
    rescue OpenSSL::SSL::SSLError => error
      raise failure("SSL error: #{error.message}")
    end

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

    def verify_host_name(certificate)
      return if OpenSSL::SSL.verify_certificate_identity(certificate, settings.host)

      names = certificate_names(certificate)
      others = names.size > 1 ? " (and #{names.size - 1} other name#{'s' if names.size > 2})" : ''
      raise failure("server certificate for #{names.first.inspect}#{others} " \
                    "does not match host name #{settings.host.inspect}")
    end

    # One byte. IO#read reads no more than that from the socket, so the TLS
    # handshake that follows gets all its bytes. (Unlike readpartial and
    # sysread, it also honours the socket's timeout.)
    def response(socket)
      socket.read(1) || raise(failure('server closed the connection unexpectedly'))
    end

    def unencrypted(socket)
      return socket unless REQUIRED_MODES.include?(settings.sslmode)

      raise failure('server does not support SSL, but SSL was required')
    end
  end
end
