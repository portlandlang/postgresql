# frozen_string_literal: true

require 'socket'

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
      @socket = open_socket
      @reader = Protocol::Reader.new(@socket)
      start
    rescue StandardError
      @socket&.close
      raise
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

      write(Protocol::Frontend::Query.new(sql:))
      response = QueryResponse.new
      until (message = read_message).is_a?(Protocol::Backend::ReadyForQuery)
        query_message(message, response)
      end
      @transaction_status = message.transaction_status
      response.result
    end

    private

    # libpq turns off Nagle's algorithm too, so small messages go out at once.
    def open_socket
      socket = TCPSocket.new(settings.host, settings.port)
      socket.setsockopt(Socket::IPPROTO_TCP, Socket::TCP_NODELAY, 1)
      socket
    rescue SystemCallError, SocketError => error
      raise ConnectionError, "connection to #{settings.host}:#{settings.port} failed: #{error.message}"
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

    def print_notice(notice)
      warn notice
    end

    # The next message, after handling any that can arrive at any time:
    # ParameterStatus updates parameters, and notices go to the notice
    # handler.
    def read_message
      loop do
        message = @reader.read_message
        raise ConnectionError, 'server closed the connection unexpectedly' if message.nil?

        case message
        when Protocol::Backend::NoticeResponse  then @notice_handler.call(Notice.new(fields: message.fields))
        when Protocol::Backend::ParameterStatus then @parameters[message.name] = message.value
        else return message
        end
      end
    end

    def start
      write(Protocol::Frontend::StartupMessage.new(parameters: settings.startup_parameters))
      until (message = read_message).is_a?(Protocol::Backend::ReadyForQuery)
        startup_message(message)
      end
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
