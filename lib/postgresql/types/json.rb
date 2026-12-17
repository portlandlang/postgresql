# frozen_string_literal: true

module PostgreSQL
  module Types
    # json, parsed with JSON.parse. Its binary format is its text. json is
    # loaded when one's first needed.
    class JSON
      def initialize
        require 'json'
      end

      def decode(text) = ::JSON.parse(text)

      def decode_binary(data) = decode(data)
    end
  end
end
