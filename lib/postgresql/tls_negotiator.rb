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

    def context
      context = OpenSSL::SSL::SSLContext.new
      context.min_version = OpenSSL::SSL::TLS1_2_VERSION
      context.alpn_protocols = [ALPN_PROTOCOL]
      context.verify_mode = OpenSSL::SSL::VERIFY_NONE
      context
    end

    def failure(reason) = ConnectionError.new("connection to #{settings.address} failed: #{reason}")

    def handshake(socket)
      tls = OpenSSL::SSL::SSLSocket.new(socket, context)
      tls.sync_close = true
      tls.connect
      tls
    rescue OpenSSL::SSL::SSLError => error
      raise failure("SSL error: #{error.message}")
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
