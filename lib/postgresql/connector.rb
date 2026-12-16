# frozen_string_literal: true

module PostgreSQL
  # Opens a Channel to the server and finishes startup on it, as the
  # settings say.
  class Connector
    # The BackendKeyData the server sent: what a cancel request needs.
    attr_reader :backend_key_data

    # The Channel, ready for queries, once connected.
    attr_reader :channel

    attr_reader :settings

    # :idle, :in_transaction or :failed, as of the startup's ReadyForQuery.
    attr_reader :transaction_status

    def initialize(settings)
      @settings = settings
    end

    # Connects, all within settings.connect_timeout, and returns self. As in
    # libpq, sslmode allow or prefer tries once more, with TLS the other way
    # round, if the server rejects the connection or TLS fails. The last
    # attempt's error is the one raised.
    def connect
      deadline = Deadline.new(settings.connect_timeout)
      tls_attempts = TLSNegotiator.new(settings).attempts
      tls_attempts.each_with_index do |tls, index|
        attempt(deadline, tls:)
        return self
      rescue ServerError, SSLError
        raise if index == tls_attempts.size - 1
      end
    end

    # Asks the server, on a new connection, to cancel the query its process
    # with backend_key_data is running. It's encrypted if tls, like libpq's
    # PQcancelBlocking does for encrypted connections. Waits, within
    # settings.connect_timeout, for the server to close it.
    def cancel(backend_key_data, tls:)
      deadline = Deadline.new(settings.connect_timeout)
      socket = open_socket(deadline, tls:)
      socket.to_io.timeout = deadline.remaining
      socket.write(Protocol::Frontend::CancelRequest.new(**backend_key_data.to_h).encode)
      wait_for_close(socket)
    rescue IO::TimeoutError
      raise ConnectionError, "cancel request to #{settings.address} failed: timeout expired"
    ensure
      socket&.close
    end

    # The server process serving the connection.
    def process_id = backend_key_data&.process_id

    # The protocol version the server and client settled on, as "3.0" or
    # "3.2".
    def protocol_version = "#{@protocol_version >> 16}.#{@protocol_version & 0xFFFF}"

    private

    # Opens the socket, starts TLS if tls, and finishes startup.
    def attempt(deadline, tls:)
      socket = open_socket(deadline, tls:)
      @channel = Channel.new(socket)
      @protocol_version = settings.protocol_version
      start(deadline)
    rescue IO::TimeoutError
      socket&.close
      raise ConnectionError, "connection to #{settings.address} failed: timeout expired"
    rescue StandardError
      socket&.close
      raise
    end

    # The server closes the connection once it has a cancel request, with
    # no TLS close_notify; that's fine too.
    def wait_for_close(socket)
      socket.read(1)
      nil
    rescue OpenSSL::SSL::SSLError, SystemCallError
      nil
    end

    # The StartupMessage, which opens the conversation with the server.
    def opening_message
      Protocol::Frontend::StartupMessage.new(parameters: settings.startup_parameters,
                                             protocol_version: settings.protocol_version)
    end

    # The server carries on with the newest protocol version it supports,
    # which has to be one asked for and no older than the minimum. No _pq_
    # options are asked for, so there are none it can't recognize.
    def negotiate(message)
      raise ProtocolError, 'invalid NegotiateProtocolVersion from the server' unless valid_negotiation?(message)

      @protocol_version = message.newest_version
      return if @protocol_version >= settings.minimum_protocol_version

      raise ConnectionError, "server only supports protocol version #{protocol_version}, " \
                             "but min_protocol_version was set to #{settings.min_protocol_version}"
    end

    # A version no newer than asked for, and not 3.1, which was never used.
    def valid_negotiation?(message)
      version = message.newest_version
      never_used = Protocol::VERSION_3_0 + 1
      version <= settings.protocol_version && version != never_used && message.unrecognized_options.empty?
    end

    # The socket to talk over, encrypted if tls. Closed if TLS can't be
    # started.
    def open_socket(deadline, tls:)
      socket = SocketOpener.new(settings).open(timeout: deadline.remaining)
      return socket unless tls

      socket.timeout = deadline.remaining
      TLSNegotiator.new(settings).negotiate(socket)
    rescue StandardError
      socket&.close
      raise
    end

    # Startup must finish by the deadline. The socket's timeout is reset to
    # what's left before each message, then cleared.
    def start(deadline)
      authenticator = Authenticator.new(settings, server_certificate: @channel.server_certificate)
      @channel.timeout = deadline.remaining
      @channel.write(opening_message)
      until (message = @channel.read_message).is_a?(Protocol::Backend::ReadyForQuery)
        startup_message(message, authenticator)
        @channel.timeout = deadline.remaining
      end
      @channel.timeout = nil
      @transaction_status = message.transaction_status
    end

    def startup_message(message, authenticator)
      case message
      when Protocol::Backend::Authentication then authenticate(message, authenticator)
      when Protocol::Backend::BackendKeyData then @backend_key_data = message
      when Protocol::Backend::ErrorResponse  then raise ServerError.for(message.fields)
      when Protocol::Backend::NegotiateProtocolVersion then negotiate(message)
      else raise ProtocolError, "unexpected #{message.class.name} during startup"
      end
    end

    def authenticate(request, authenticator)
      response = authenticator.response_to(request)
      @channel.write(response) if response
    end
  end
end
