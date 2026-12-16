# frozen_string_literal: true

module PostgreSQL
  module Protocol
    # Builds a message's bytes. Integers are big-endian; strings are
    # null-terminated.
    class Writer
      def initialize
        @payload = String.new(encoding: Encoding::BINARY)
      end

      def int16(value)
        @payload << [value].pack('s>')
        self
      end

      def int32(value)
        @payload << [value].pack('l>')
        self
      end

      def cstring(value)
        @payload << value.to_s.b << "\0"
        self
      end

      def byte(value)
        @payload << value.b
        self
      end

      def bytes(value)
        @payload << value.b
        self
      end

      # The message: its type byte (none for a startup message), its length
      # (which counts itself), then the payload.
      def to_message(type = nil)
        length = [@payload.bytesize + 4].pack('l>')
        "#{type}#{length}#{@payload}".b
      end
    end
  end
end
