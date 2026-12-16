# frozen_string_literal: true

module PostgreSQL
  # A connection to a PostgreSQL server. It connects and finishes startup
  # when created. Close it when done.
  class Connection
    # The server process serving this connection.
    attr_reader :process_id

    attr_reader :settings

    # :idle, :in_transaction or :failed, as of the last ReadyForQuery.
    attr_reader :transaction_status

    # Takes a postgresql:// URL, keyword options (see ConnectionSettings), or
    # both.
    def initialize(url = nil, **)
      @settings = ConnectionSettings.new(url:, **)
      connect
    end

    def close = @channel.close

    def closed? = @channel.closed?

    # The Ruby Encoding for the server's client_encoding: what text comes
    # back in, and what queries are converted to.
    def encoding = @channel.encoding

    # Calls the block with each Notice the server sends from now on, in place
    # of the default, which prints it to stderr like libpq does.
    def on_notice(&) = @channel.on_notice(&)

    # The server's reported settings, by name: server_version,
    # server_encoding, client_encoding, TimeZone, and others.
    def parameters = @channel.parameters

    # Runs sql as a simple query and returns a Result. sql can hold several
    # statements; the Result is the last one's. Raises ServerError if the
    # server reports an error, after which the connection is still usable.
    def query(sql)
      raise ConnectionError, 'connection is closed' if closed?

      @channel.write(Protocol::Frontend::Query.new(sql: outgoing_text(sql)))
      response = QueryResponse.new(encoding:)
      until (message = @channel.read_message).is_a?(Protocol::Backend::ReadyForQuery)
        query_message(message, response)
      end
      @transaction_status = message.transaction_status
      response.result
    end

    # Whether the connection is encrypted with TLS.
    def ssl? = @channel.ssl?

    private

    # Opens the socket, starts TLS if the settings call for it, and finishes
    # startup, all within settings.connect_timeout.
    def connect
      deadline = Deadline.new(settings.connect_timeout)
      socket = open_socket(deadline)
      @channel = Channel.new(socket)
      start(deadline)
    rescue IO::TimeoutError
      socket&.close
      raise ConnectionError, "connection to #{settings.address} failed: timeout expired"
    rescue StandardError
      socket&.close
      raise
    end

    # The socket to talk over, encrypted if the settings call for it. Closed
    # if TLS can't be started.
    def open_socket(deadline)
      socket = SocketOpener.new(settings).open(timeout: deadline.remaining)
      secure(socket, deadline)
    rescue StandardError
      socket&.close
      raise
    end

    def query_message(message, response)
      case message
      when Protocol::Backend::CommandComplete    then response.complete(message.tag)
      when Protocol::Backend::DataRow            then response.add_row(message.values)
      when Protocol::Backend::EmptyQueryResponse then response.empty
      when Protocol::Backend::ErrorResponse      then response.fail(message.fields)
      when Protocol::Backend::RowDescription     then response.describe(message.fields)
      else raise ProtocolError, "unexpected #{message.class.name} in a query response"
      end
    end

    # Text converted to the client encoding. With a binary client encoding
    # (SQL_ASCII), the bytes go as they are.
    def outgoing_text(text)
      return text if encoding == Encoding::BINARY

      text.encode(encoding)
    end

    def secure(socket, deadline)
      negotiator = TLSNegotiator.new(settings)
      return socket unless negotiator.attempt?

      socket.timeout = deadline.remaining
      negotiator.negotiate(socket)
    end

    # Startup must finish by the deadline. The socket's timeout is reset to
    # what's left before each message, then cleared.
    def start(deadline)
      authenticator = Authenticator.new(settings)
      @channel.timeout = deadline.remaining
      @channel.write(Protocol::Frontend::StartupMessage.new(parameters: settings.startup_parameters))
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
