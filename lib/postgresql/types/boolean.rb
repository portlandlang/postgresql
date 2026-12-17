# frozen_string_literal: true

module PostgreSQL
  module Types
    # bool, which the server sends as "t" or "f", or in binary as a byte, 1
    # or 0.
    class Boolean
      def decode(text) = text == 't' # rubocop:disable Naming/PredicateMethod -- a decoder, like the others

      def decode_binary(data) = data.getbyte(0) == 1 # rubocop:disable Naming/PredicateMethod -- the same
    end
  end
end
