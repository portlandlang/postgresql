# frozen_string_literal: true

module PostgreSQL
  # Decodes rows of one result, with each column's decoder from a
  # TypeRegistry, chosen once, for the column's format. NULLs, and values
  # with no decoder, are left as they are.
  class RowDecoder
    # encoding is the client encoding, which binary values with a decoder
    # are put in first, for those of text types.
    def initialize(fields, types, encoding:)
      @encoding = encoding
      @binary = fields.map { it.format == :binary }
      @decoders = fields.map { it.format == :binary ? types.binary_decoder(it.type_oid) : types.decoder(it.type_oid) }
      @columns = @decoders.each_index.select { @decoders[it] }
    end

    # values with each one that has a decoder decoded.
    def decode(values)
      return values if @columns.empty?

      decoded = values.dup
      @columns.each do |index|
        value = decoded[index]
        decoded[index] = decode_value(index, value) unless value.nil?
      end
      decoded
    end

    # result with its rows decoded.
    def decode_result(result)
      return result if @columns.empty?

      Result.new(fields: result.fields, rows: result.rows.map { decode(it) }, command_tag: result.command_tag)
    end

    private

    def decode_value(index, value)
      return @decoders[index].decode(value) unless @binary[index]

      @decoders[index].decode_binary(value.force_encoding(@encoding))
    end
  end
end
