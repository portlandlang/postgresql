# frozen_string_literal: true

module PostgreSQL
  module Protocol
    # Reads backend messages from an IO: a type byte, a length that counts
    # itself, then the payload.
    class Reader
      HEADER_SIZE = 5

      def initialize(io, decoder: Decoder.new)
        @io = io
        @decoder = decoder
      end

      # The next message, or nil when the stream has ended between messages.
      def read_message
        header = read_header
        return if header.nil?

        type, length = header_fields(header)
        payload = read_exactly(length - 4)
        @decoder.decode(type:, payload: Payload.new(payload))
      end

      # Whether a message, or the end of the stream, arrives within timeout
      # seconds; nil waits indefinitely. Bytes already read into a buffer,
      # the IO's or a TLS socket's, count. It reads a message's first byte
      # to find out, and keeps it for read_message.
      def wait(timeout)
        return true if @first_byte

        deadline = Deadline.new(timeout)
        while (byte = @io.read_nonblock(1, exception: false)).is_a?(Symbol)
          return false unless io_ready?(byte, deadline)
        end
        @first_byte = byte
        true
      rescue IO::TimeoutError
        false
      end

      private

      # Waits until the IO is ready, as read_nonblock asked (:wait_readable
      # or, for a TLS socket, :wait_writable), by the deadline.
      def io_ready?(wait, deadline)
        io = @io.to_io
        wait == :wait_writable ? io.wait_writable(deadline.remaining) : io.wait_readable(deadline.remaining)
      end

      # The type byte and length, with the type byte wait read, if it did.
      def read_header
        first_byte = @first_byte
        @first_byte = nil
        return @io.read(HEADER_SIZE) if first_byte.nil?

        first_byte + @io.read(HEADER_SIZE - 1).to_s
      end

      def header_fields(header)
        raise ProtocolError, 'stream ended in the middle of a message' if header.bytesize < HEADER_SIZE

        type = header.byteslice(0, 1)
        length = header.byteslice(1, 4).unpack1('l>')
        raise ProtocolError, "message #{type.inspect} has an invalid length: #{length}" if length < 4

        [type, length]
      end

      def read_exactly(count)
        return ''.b if count.zero?

        bytes = @io.read(count)
        raise ProtocolError, 'stream ended in the middle of a message' if bytes.nil? || bytes.bytesize < count

        bytes
      end
    end
  end
end
