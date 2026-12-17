# frozen_string_literal: true

module PostgreSQL
  module Types
    # numeric, as BigDecimal, which keeps every digit, and has NaN and the
    # infinities too. bigdecimal is loaded when one's first needed.
    class Numeric
      def initialize
        require 'bigdecimal'
      end

      def decode(text) = BigDecimal(text)
    end
  end
end
