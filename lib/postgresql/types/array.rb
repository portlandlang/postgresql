# frozen_string_literal: true

module PostgreSQL
  module Types
    # Arrays, as Arrays, nested for more than one dimension, with each
    # element decoded by element (or left a String if it's nil). NULL is
    # nil.
    class Array
      # element is the elements' type; delimiter is the one the element type
      # has, its pg_type.typdelim: "," for all but a few, like box's ";".
      def initialize(element:, delimiter: ',')
        @element = element
        @delimiter = delimiter
      end

      def decode(text) = ArrayParser.new(text, element: @element, delimiter: @delimiter).parse
    end
  end
end
