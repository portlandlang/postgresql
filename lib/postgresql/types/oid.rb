# frozen_string_literal: true

module PostgreSQL
  module Types
    # oid, as Integer. In binary, it's 4 bytes, big-endian and unsigned.
    class Oid
      def decode(text) = Integer(text, 10)

      def decode_binary(data) = data.unpack1('N')
    end
  end
end
