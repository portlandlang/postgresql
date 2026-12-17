# frozen_string_literal: true

module PostgreSQL
  module Types
    # jsonb: in text, like JSON. In binary, it's a version byte, 1, then the
    # text.
    class Jsonb < JSON
      VERSION = 1

      def decode_binary(data)
        version = data.getbyte(0)
        raise ProtocolError, "unsupported binary jsonb version #{version}" unless version == VERSION

        decode(data.byteslice(1..))
      end
    end
  end
end
