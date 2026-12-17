# frozen_string_literal: true

module PostgreSQL
  module Types
    # int2, int4 and int8, as Integer. In binary, they're big-endian and
    # signed, in 2, 4 or 8 bytes.
    class Integer
      BINARY_FORMATS = { 2 => 's>', 4 => 'l>', 8 => 'q>' }.freeze

      def decode(text) = Integer(text, 10)

      def decode_binary(data) = data.unpack1(BINARY_FORMATS.fetch(data.bytesize))
    end
  end
end
