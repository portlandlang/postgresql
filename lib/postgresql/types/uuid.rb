# frozen_string_literal: true

module PostgreSQL
  module Types
    # uuid, as its usual text: 8-4-4-4-12 hex digits. In binary, it's 16
    # bytes. In text format it needs no decoding, so it only gets this one in
    # binary.
    class Uuid
      def decode(text) = text

      def decode_binary(data)
        hex = data.unpack1('H*')
        "#{hex[0, 8]}-#{hex[8, 4]}-#{hex[12, 4]}-#{hex[16, 4]}-#{hex[20, 12]}"
      end
    end
  end
end
