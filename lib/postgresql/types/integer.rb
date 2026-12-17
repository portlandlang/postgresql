# frozen_string_literal: true

module PostgreSQL
  module Types
    # int2, int4, int8 and oid, as Integer.
    class Integer
      def decode(text) = Integer(text, 10)
    end
  end
end
