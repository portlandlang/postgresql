# frozen_string_literal: true

module PostgreSQL
  module Protocol
    # Reads the fields of one message's payload, in order. Integers are
    # big-endian; strings are null-terminated.
    class Payload
      def initialize(bytes)
        @bytes = bytes.b
        @position = 0
      end

      def byte = bytes(1)

      def bytes(count)
        raise ProtocolError, 'message is shorter than its fields' if @position + count > @bytes.bytesize

        value = @bytes.byteslice(@position, count)
        @position += count
        value
      end

      def cstring
        terminator = @bytes.index("\0", @position)
        raise ProtocolError, 'string in message is missing its terminator' unless terminator

        value = @bytes.byteslice(@position, terminator - @position)
        @position = terminator + 1
        value
      end

      def int16 = bytes(2).unpack1('s>')

      def int32 = bytes(4).unpack1('l>')

      def rest = bytes(@bytes.bytesize - @position)

      def uint32 = bytes(4).unpack1('L>')
    end
  end
end
