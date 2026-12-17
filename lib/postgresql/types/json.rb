# frozen_string_literal: true

module PostgreSQL
  module Types
    # json and jsonb, parsed with JSON.parse. json is loaded when one's first
    # needed.
    class JSON
      def initialize
        require 'json'
      end

      def decode(text) = ::JSON.parse(text)
    end
  end
end
