# frozen_string_literal: true

module PostgreSQL
  module Types
    # bool, which the server sends as "t" or "f".
    class Boolean
      def decode(text) = text == 't' # rubocop:disable Naming/PredicateMethod -- a decoder, like the others
    end
  end
end
