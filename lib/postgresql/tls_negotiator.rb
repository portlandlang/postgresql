# frozen_string_literal: true

require 'ipaddr'
require 'openssl'

module PostgreSQL
  # Starts TLS as the settings' sslmode and sslnegotiation say: by asking the
  # server with an SSLRequest, then starting it if the server agrees, or
  # straight away (direct TLS). As in libpq, TLS is never tried over a Unix
  # socket.
  class TLSNegotiator
    # The modes that fail rather than carry on unencrypted.
    REQUIRED_MODES = %w[require verify-ca verify-full].freeze

    attr_reader :settings

    def initialize(settings)
      @settings = settings
    end

    # Whether to try TLS on each attempt to connect, in order, as in libpq.
    # With allow, TLS is tried if the server rejects a connection without it;
    # with prefer, the other way round.
    def attempts
      return [false] if settings.unix_socket?

      case settings.sslmode
      when 'disable' then [false]
      when 'allow'   then [false, true]
      when 'prefer'  then [true, false]
      else [true]
      end
    end

    # Returns the socket to carry on with: a TLS socket over socket, or
    # socket itself if the server won't do TLS and sslmode allows that.
    # Raises SSLError if TLS can't be started as the settings say.
    def negotiate(socket)
      return direct(socket) if settings.sslnegotiation == 'direct'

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

    # TLS from the first byte (PostgreSQL 17+). The server has to agree to
    # the postgresql ALPN protocol, which shows it knows what's coming, as
    # libpq insists.
    def direct(socket)
      tls = handshake(socket)
      return tls if tls.alpn_protocol == TLSContext::ALPN_PROTOCOL

      raise ssl_failure('direct SSL connection was established without ALPN protocol negotiation extension')
    end

    def failure(reason) = ConnectionError.new("connection to #{settings.address} failed: #{reason}")

    def handshake(socket)
      tls = tls_socket(socket)
      tls.connect
      verify_host_name(tls.peer_cert) if settings.sslmode == 'verify-full'
      tls
    rescue OpenSSL::SSL::SSLError => error
      raise ssl_failure("SSL error: #{error.message}")
    end

    def ip_address?(host)
      IPAddr.new(host)
      true
    rescue IPAddr::InvalidAddressError
      false
    end

    # SNI carries host names only, so as in libpq, not IP addresses.
    def server_name_indication? = settings.sslsni == '1' && !ip_address?(settings.host)

    def ssl_failure(reason) = SSLError.new("connection to #{settings.address} failed: #{reason}")

    # Closing it closes socket too.
    def tls_socket(socket)
      tls = OpenSSL::SSL::SSLSocket.new(socket, TLSContext.new(settings).build)
      tls.sync_close = true
      tls.hostname = settings.host if server_name_indication?
      tls
    end

    def verify_host_name(certificate)
      return if OpenSSL::SSL.verify_certificate_identity(certificate, settings.host)

      names = certificate_names(certificate)
      others = names.size > 1 ? " (and #{names.size - 1} other name#{'s' if names.size > 2})" : ''
      raise ssl_failure("server certificate for #{names.first.inspect}#{others} " \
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

      raise ssl_failure('server does not support SSL, but SSL was required')
    end
  end
end
