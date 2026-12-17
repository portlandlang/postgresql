# frozen_string_literal: true

module PostgreSQL
  # Decodes rows of one result, with each column's decoder from a
  # TypeRegistry, chosen once. Binary-format columns, and NULLs, are left
  # as they are.
  class RowDecoder
    def initialize(fields, types)
      @decoders = fields.map { it.format == :text ? types.decoder(it.type_oid) : nil }
      @columns = @decoders.each_index.select { @decoders[it] }
    end

    # values with each one that has a decoder decoded.
    def decode(values)
      return values if @columns.empty?

      decoded = values.dup
      @columns.each do |index|
        value = decoded[index]
        decoded[index] = @decoders[index].decode(value) unless value.nil?
      end
      decoded
    end

    # result with its rows decoded.
    def decode_result(result)
      return result if @columns.empty?

      Result.new(fields: result.fields, rows: result.rows.map { decode(it) }, command_tag: result.command_tag)
    end
  end
end
