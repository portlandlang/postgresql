# frozen_string_literal: true

module PostgreSQL
  module Types
    # float4 and float8, as Float, with the server's special values. In
    # binary, they're big-endian IEEE 754, in 4 or 8 bytes.
    class Float
      BINARY_FORMATS = { 4 => 'g', 8 => 'G' }.freeze
      SPECIAL_VALUES = {
        '-Infinity' => -::Float::INFINITY,
        'Infinity' => ::Float::INFINITY,
        'NaN' => ::Float::NAN
      }.freeze

      def decode(text) = SPECIAL_VALUES.fetch(text) { Float(text) }

      def decode_binary(data) = data.unpack1(BINARY_FORMATS.fetch(data.bytesize))
    end
  end
end
