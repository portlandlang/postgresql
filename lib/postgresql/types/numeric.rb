# frozen_string_literal: true

module PostgreSQL
  module Types
    # numeric, as BigDecimal, which keeps every digit, and has NaN and the
    # infinities too. bigdecimal is loaded when one's first needed.
    #
    # In binary, it's a count of digits, a weight, a sign and a display
    # scale, each 2 bytes, then the digits, 2 bytes each, in base 10,000.
    # The first digit is worth 10,000 to the power of the weight.
    class Numeric
      NEGATIVE = 0x4000
      SPECIAL_SIGNS = { 0xC000 => 'NaN', 0xD000 => 'Infinity', 0xF000 => '-Infinity' }.freeze

      def initialize
        require 'bigdecimal'
      end

      def decode(text) = BigDecimal(text)

      def decode_binary(data)
        digit_count, weight, sign = data.unpack('s>s>S>')
        return BigDecimal(SPECIAL_SIGNS.fetch(sign)) if SPECIAL_SIGNS.key?(sign)

        digits = data.unpack("@8n#{digit_count}").map { format('%04d', it) }.join
        BigDecimal("#{'-' if sign == NEGATIVE}0.#{digits}0E#{(weight + 1) * 4}")
      end
    end
  end
end
