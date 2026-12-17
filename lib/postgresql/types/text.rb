# frozen_string_literal: true

module PostgreSQL
  module Types
    # text, varchar, bpchar, name, "char" and enums, whose binary format is
    # their text, in the client encoding. In text format they need no
    # decoding, so they only get this one in binary.
    class Text
      def decode(text) = text

      def decode_binary(data) = data
    end
  end
end
