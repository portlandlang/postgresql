# frozen_string_literal: true

module PostgreSQL
  module Protocol
    module Frontend
      # Binds values to a prepared statement's parameters, making a portal to
      # run it with. Both can be named or unnamed ("").
      #
      # values are Strings, sent as their bytes, or nil for NULL.
      # parameter_formats and result_formats are :text or :binary: none means
      # all text, one applies to all, or one each. Others raise
      # ArgumentError.
      Bind = Data.define(:portal, :statement, :parameter_formats, :values, :result_formats) do
        def initialize(values:, portal: '', statement: '', parameter_formats: [], result_formats: [])
          unknown = (parameter_formats + result_formats).find { !FORMAT_CODES.key?(it) }
          raise ArgumentError, "format must be :text or :binary, not #{unknown.inspect}" if unknown

          super
        end

        def encode
          writer = Writer.new.cstring(portal).cstring(statement)
          formats(writer, parameter_formats)
          writer.int16(values.size)
          values.each { value(writer, it) }
          formats(writer, result_formats)
          writer.to_message('B')
        end

        private

        def formats(writer, formats)
          writer.int16(formats.size)
          formats.each { writer.int16(FORMAT_CODES.fetch(it)) }
        end

        def value(writer, value)
          return writer.int32(-1) if value.nil?

          writer.int32(value.bytesize).bytes(value)
        end
      end
    end
  end
end
