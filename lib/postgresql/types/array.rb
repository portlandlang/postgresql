# frozen_string_literal: true

module PostgreSQL
  module Types
    # Arrays, as Arrays, nested for more than one dimension, with each
    # element decoded by element (or left a String if it's nil). NULL is
    # nil.
    class Array
      # element is the elements' type, and binary_element their type for the
      # binary format, if it has one where element doesn't, like text's.
      # delimiter is the one the element type has, its pg_type.typdelim: ","
      # for all but a few, like box's ";".
      def initialize(element:, binary_element: element, delimiter: ',')
        @element = element
        @binary_element = binary_element
        @delimiter = delimiter
      end

      def decode(text) = ArrayParser.new(text, element: @element, delimiter: @delimiter).parse

      def decode_binary(data) = BinaryArrayParser.new(data, element: @binary_element).parse
    end
  end
end
