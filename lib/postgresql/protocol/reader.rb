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
        header = @io.read(HEADER_SIZE)
        return if header.nil?

        type, length = header_fields(header)
        payload = read_exactly(length - 4)
        @decoder.decode(type:, payload: Payload.new(payload))
      end

      private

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
