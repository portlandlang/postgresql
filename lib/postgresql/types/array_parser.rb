# frozen_string_literal: true

module PostgreSQL
  module Types
    # Parses an array in the server's text format: {1,2,3}, {{1,2},{3,4}},
    # {"a b","with \"quotes\"",NULL}, or [0:2]={…} when the lower bound
    # isn't 1. It moves through the text by byte offset, which is safe
    # because every character with a meaning here is ASCII.
    class ArrayParser
      BACKSLASH = '\\'.ord
      CLOSE = '}'.ord
      OPEN = '{'.ord
      QUOTE = '"'.ord
      QUOTED_STOP = /["\\]/
      WHITESPACE = [' '.ord, "\t".ord, "\n".ord, "\r".ord].freeze

      def initialize(text, element:, delimiter:)
        @text = text
        @element = element
        @delimiter = delimiter.ord
        @unquoted_stop = Regexp.union(delimiter, '}')
        @position = 0
      end

      def parse
        @position = @text.byteindex('=') + 1 if @text.start_with?('[')
        array
      end

      private

      def array
        expect(OPEN)
        elements = []
        skip_whitespace
        return elements if take(CLOSE)

        loop do
          elements << element
          skip_whitespace
          return elements if take(CLOSE)

          expect(@delimiter)
        end
      end

      def element
        skip_whitespace
        case @text.getbyte(@position)
        when OPEN  then array
        when QUOTE then decode(quoted)
        else unquoted
        end
      end

      def decode(text) = @element ? @element.decode(text) : text

      # A quoted element, with \" and \\ unescaped.
      def quoted
        @position += 1
        value = @text.byteslice(0, 0)
        loop do
          stop = @text.byteindex(QUOTED_STOP, @position) or malformed
          value << @text.byteslice(@position, stop - @position)
          @position = stop + 1
          return value if @text.getbyte(stop) == QUOTE

          value << @text.byteslice(@position, 1)
          @position += 1
        end
      end

      # An unquoted element, up to the delimiter or the end of the array.
      # NULL, in any case, is nil.
      def unquoted
        stop = @text.byteindex(@unquoted_stop, @position) or malformed
        value = @text.byteslice(@position, stop - @position).strip
        @position = stop
        value.casecmp?('NULL') ? nil : decode(value)
      end

      def expect(byte)
        malformed unless take(byte)
      end

      def take(byte)
        return false unless @text.getbyte(@position) == byte

        @position += 1
      end

      def skip_whitespace
        @position += 1 while WHITESPACE.include?(@text.getbyte(@position))
      end

      def malformed = raise(ProtocolError, "malformed array: #{@text.byteslice(0, 64).inspect}")
    end
  end
end
