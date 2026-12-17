# frozen_string_literal: true

module PostgreSQL
  module Types
    # bytea, as a binary String. The server sends it in hex (\x0a1b…), its
    # default bytea_output, or with backslash escapes (\\ and \ooo octal). In
    # binary, it's the bytes themselves.
    class Bytea
      ESCAPE = /\\(\\|[0-7]{3})/
      HEX_PREFIX = '\x'

      def decode_binary(data) = data.b

      def decode(text)
        return [text.byteslice(2..)].pack('H*') if text.start_with?(HEX_PREFIX)

        text.b.gsub(ESCAPE) do
          escape = Regexp.last_match(1)
          escape == '\\' ? '\\' : escape.to_i(8).chr
        end
      end
    end
  end
end
