# frozen_string_literal: true

module PostgreSQL
  # Opens a Channel to the server and finishes startup on it, as the
  # settings say.
  class Connector
    # The Channel, ready for queries, once connected.
    attr_reader :channel

    # The server process serving the connection.
    attr_reader :process_id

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

    private

    # Opens the socket, starts TLS if tls, and finishes startup.
    def attempt(deadline, tls:)
      socket = open_socket(deadline, tls:)
      @channel = Channel.new(socket)
      start(deadline)
    rescue IO::TimeoutError
      socket&.close
      raise ConnectionError, "connection to #{settings.address} failed: timeout expired"
    rescue StandardError
      socket&.close
      raise
    end

    # The StartupMessage, which opens the conversation with the server.
    def opening_message = Protocol::Frontend::StartupMessage.new(parameters: settings.startup_parameters)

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
      when Protocol::Backend::BackendKeyData then @process_id = message.process_id
      when Protocol::Backend::ErrorResponse  then raise ServerError.for(message.fields)
      else raise ProtocolError, "unexpected #{message.class.name} during startup"
      end
    end

    def authenticate(request, authenticator)
      response = authenticator.response_to(request)
      @channel.write(response) if response
    end
  end
end
