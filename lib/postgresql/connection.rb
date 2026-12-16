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
      @parameters = {}
      @notice_handler = method(:print_notice)
      @decoder = Protocol::Decoder.new
      connect
    end

    def close
      return if closed?

      begin
        write(Protocol::Frontend::Terminate.new)
      rescue IOError, SystemCallError
        # The server has already gone; closing the socket is all that's left.
      end
      @socket.close
    end

    def closed? = @socket.closed?

    # The Ruby Encoding for the server's client_encoding: what text comes
    # back in, and what queries are converted to.
    def encoding = @decoder.encoding

    # Calls the block with each Notice the server sends from now on, in place
    # of the default, which prints it to stderr like libpq does.
    def on_notice(&block)
      @notice_handler = block
    end

    # The server's reported settings, by name: server_version,
    # server_encoding, client_encoding, TimeZone, and others.
    def parameters = @parameters.dup

    # Runs sql as a simple query and returns a Result. sql can hold several
    # statements; the Result is the last one's. Raises ServerError if the
    # server reports an error, after which the connection is still usable.
    def query(sql)
      raise ConnectionError, 'connection is closed' if closed?

      write(Protocol::Frontend::Query.new(sql: outgoing_text(sql)))
      response = QueryResponse.new(encoding:)
      until (message = read_message).is_a?(Protocol::Backend::ReadyForQuery)
        query_message(message, response)
      end
      @transaction_status = message.transaction_status
      response.result
    end

    private

    # Opens the socket and finishes startup, within settings.connect_timeout.
    def connect
      deadline = Deadline.new(settings.connect_timeout)
      @socket = SocketOpener.new(settings).open(timeout: deadline.remaining)
      @reader = Protocol::Reader.new(@socket, decoder: @decoder)
      start(deadline)
    rescue IO::TimeoutError
      @socket&.close
      raise ConnectionError, "connection to #{settings.address} failed: timeout expired"
    rescue StandardError
      @socket&.close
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

    def parameter_status(message)
      @parameters[message.name] = message.value
      @decoder.encoding = Encodings.new.ruby_encoding(message.value) if message.name == 'client_encoding'
    end

    def print_notice(notice) = warn(notice)

    # The next message, after handling any that can arrive at any time:
    # ParameterStatus updates parameters (and the encoding), and notices go to
    # the notice handler.
    def read_message
      loop do
        message = @reader.read_message
        raise ConnectionError, 'server closed the connection unexpectedly' if message.nil?

        case message
        when Protocol::Backend::NoticeResponse  then @notice_handler.call(Notice.new(fields: message.fields))
        when Protocol::Backend::ParameterStatus then parameter_status(message)
        else return message
        end
      end
    end

    # Startup must finish by the deadline. The socket's timeout is reset to
    # what's left before each message, then cleared.
    def start(deadline)
      @socket.timeout = deadline.remaining
      write(Protocol::Frontend::StartupMessage.new(parameters: settings.startup_parameters))
      until (message = read_message).is_a?(Protocol::Backend::ReadyForQuery)
        startup_message(message)
        @socket.timeout = deadline.remaining
      end
      @socket.timeout = nil
      @transaction_status = message.transaction_status
    end

    def startup_message(message)
      case message
      when Protocol::Backend::AuthenticationOk then nil
      when Protocol::Backend::BackendKeyData   then @process_id = message.process_id
      when Protocol::Backend::ErrorResponse    then raise ServerError.for(message.fields)
      else raise ProtocolError, "unexpected #{message.class.name} during startup"
      end
    end

    def write(message)
      @socket.write(message.encode)
    end
  end
end
