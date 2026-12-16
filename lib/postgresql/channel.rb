# frozen_string_literal: true

module PostgreSQL
  # The stream of messages to and from a server, over an open socket. It
  # handles the messages that can arrive at any time: ParameterStatus updates
  # parameters (and the encoding), notices go to the notice handler, and
  # notifications are kept until asked for.
  class Channel
    def initialize(socket)
      @socket = socket
      @decoder = Protocol::Decoder.new
      @reader = Protocol::Reader.new(socket, decoder: @decoder)
      @notice_handler = method(:print_notice)
      @notifications = []
      @parameters = {}
    end

    # Says goodbye to the server, then closes the socket.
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

    # The Ruby Encoding for the server's client_encoding.
    def encoding = @decoder.encoding

    # Calls the block with each Notice from now on, in place of the default,
    # which prints it to stderr like libpq does.
    def on_notice(&block)
      @notice_handler = block
    end

    # The server's reported settings, by name.
    def parameters = @parameters.dup

    # The next message that isn't a ParameterStatus, notice or notification.
    # Raises ConnectionError if the server has closed the connection.
    def read_message
      loop do
        message = handle(receive)
        return message if message
      end
    end

    # The oldest Notification not yet asked for, waiting up to timeout
    # seconds (nil waits indefinitely) for one to arrive. nil if none does.
    # Only call it between queries.
    def wait_for_notification(timeout)
      deadline = Deadline.new(timeout)
      while @notifications.empty? && @reader.wait(seconds_left(deadline))
        message = handle(receive)
        raise ProtocolError, "unexpected #{message.class.name} between queries" if message
      end
      @notifications.shift
    end

    # The server's TLS certificate, or nil without TLS.
    def server_certificate = (@socket.peer_cert if ssl?)

    # Whether the socket is a TLS one.
    def ssl? = @socket.is_a?(OpenSSL::SSL::SSLSocket)

    # The most seconds to wait on each read or write; nil waits indefinitely.
    # Past it, they raise IO::TimeoutError. A TLS socket's reads and writes
    # wait on the socket under it.
    def timeout=(seconds)
      @socket.to_io.timeout = seconds
    end

    # Sends the messages together, in one write. Raises ConnectionError if
    # the server has gone.
    def write(*messages)
      @socket.write(messages.map(&:encode).join)
    rescue Errno::ECONNRESET, Errno::EPIPE
      raise ConnectionError, 'server closed the connection unexpectedly'
    rescue SystemCallError, OpenSSL::SSL::SSLError => error
      raise ConnectionError, "could not send data to server: #{error.message}"
    end

    private

    # libpq's words for a connection that breaks. Timeouts (IO::TimeoutError)
    # go through as they are, for the caller to describe.
    def receive
      @reader.read_message
    rescue Errno::ECONNRESET
      raise ConnectionError, 'server closed the connection unexpectedly'
    rescue SystemCallError, OpenSSL::SSL::SSLError => error
      raise ConnectionError, "could not receive data from server: #{error.message}"
    end

    # Handles the messages that can arrive at any time, and returns any
    # other message.
    def handle(message)
      case message
      when nil then raise ConnectionError, 'server closed the connection unexpectedly'
      when Protocol::Backend::NoticeResponse       then @notice_handler.call(Notice.new(fields: message.fields))
      when Protocol::Backend::NotificationResponse then @notifications << notification(message)
      when Protocol::Backend::ParameterStatus      then parameter_status(message)
      else return message
      end
      nil
    end

    def notification(message)
      Notification.new(channel: message.channel, payload: message.payload, process_id: message.process_id)
    end

    # Seconds left until the deadline, or 0 once it's passed.
    def seconds_left(deadline)
      deadline.remaining
    rescue IO::TimeoutError
      0
    end

    def parameter_status(message)
      @parameters[message.name] = message.value
      @decoder.encoding = Encodings.new.ruby_encoding(message.value) if message.name == 'client_encoding'
    end

    def print_notice(notice) = warn(notice)
  end
end
