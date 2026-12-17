# frozen_string_literal: true

module PostgreSQL
  module Types
    # float4 and float8, as Float, with the server's special values.
    class Float
      SPECIAL_VALUES = {
        '-Infinity' => -::Float::INFINITY,
        'Infinity' => ::Float::INFINITY,
        'NaN' => ::Float::NAN
      }.freeze

      def decode(text) = SPECIAL_VALUES.fetch(text) { Float(text) }
    end
  end
end
