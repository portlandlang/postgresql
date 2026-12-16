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

    # The server's reported settings, by name: server_version,
    # server_encoding, client_encoding, TimeZone, and others.
    def parameters = @parameters.dup

    private

    # libpq turns off Nagle's algorithm too, so small messages go out at once.
    def open_socket
      socket = TCPSocket.new(settings.host, settings.port)
      socket.setsockopt(Socket::IPPROTO_TCP, Socket::TCP_NODELAY, 1)
      socket
    rescue SystemCallError, SocketError => error
      raise ConnectionError, "connection to #{settings.host}:#{settings.port} failed: #{error.message}"
    end

    def read_message
      message = @reader.read_message
      raise ConnectionError, 'server closed the connection unexpectedly' if message.nil?

      message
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
      when Protocol::Backend::AuthenticationOk, Protocol::Backend::NoticeResponse then nil
      when Protocol::Backend::BackendKeyData  then @process_id = message.process_id
      when Protocol::Backend::ErrorResponse   then raise ServerError, message.fields
      when Protocol::Backend::ParameterStatus then @parameters[message.name] = message.value
      else raise ProtocolError, "unexpected #{message.class.name} during startup"
      end
    end

    def write(message)
      @socket.write(message.encode)
    end
  end
end
