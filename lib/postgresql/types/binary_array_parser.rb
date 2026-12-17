# frozen_string_literal: true

module PostgreSQL
  module Types
    # Parses an array in the server's binary format: the number of
    # dimensions, a flag for NULLs, and the element type's OID, 4 bytes each;
    # then each dimension's size and lower bound, 4 bytes each; then each
    # element, as a 4-byte length (-1 for NULL) and its bytes, in its type's
    # binary format.
    class BinaryArrayParser
      HEADER_SIZE = 12

      def initialize(data, element:)
        @data = data
        @element = element
        @position = 0
      end

      # The elements, nested an Array deep for each dimension. Lower bounds
      # are left out, as in text.
      def parse
        dimension_count = int32
        return [] if dimension_count.zero?

        @position = HEADER_SIZE
        sizes = ::Array.new(dimension_count) { int32.tap { int32 } }
        elements(sizes)
      end

      private

      def elements(sizes)
        size, *inner = sizes
        ::Array.new(size) { inner.empty? ? element : elements(inner) }
      end

      def element
        length = int32
        return if length == -1

        bytes = @data.byteslice(@position, length)
        @position += length
        @element ? @element.decode_binary(bytes) : bytes
      end

      def int32
        value = @data.unpack1('l>', offset: @position)
        @position += 4
        value
      end
    end
  end
end
