# frozen_string_literal: true

module PostgreSQL
  # Which of the Types decodes each type, by OID, for a connection with
  # decode_types. Built-in types are known from the start. Types defined
  # in the database are looked up in pg_type when first seen, through the
  # Session: a domain decodes as its base type, an array as an Array of its
  # element type, and anything else, like an enum, stays a String.
  #
  # Built-in OIDs (see Types::BuiltIn) are never looked up, so neither are
  # the types of the lookup's own columns.
  class TypeRegistry
    FIRST_DEFINED_OID = Types::BuiltIn::FIRST_DEFINED_OID

    # A domain's base type, or an array's element type and the delimiter
    # between its elements, or neither; and whether it's an enum.
    DefinedType = Data.define(:base_type, :delimiter, :element_type, :enum)

    LOOKUP_SQL = <<~SQL
      select type.oid,
             case when type.typtype = 'd' then type.typbasetype else 0 end,
             coalesce(element.typdelim, ','),
             case when type.typsubscript = 'pg_catalog.array_subscript_handler'::pg_catalog.regproc
                  then type.typelem else 0 end,
             type.typtype = 'e'
      from pg_catalog.pg_type as type
      left join pg_catalog.pg_type as element on element.oid = type.typelem
      where type.oid = any($1::pg_catalog.oid[])
    SQL

    def initialize(session)
      @session = session
      @decoders = {}
      @defined_types = {}
    end

    # The decoder for the type with oid in the text format, or nil if its
    # values stay Strings, or it's a defined type not yet looked up.
    def decoder(oid)
      return @decoders[oid] if @decoders.key?(oid)
      return if oid >= FIRST_DEFINED_OID && !@defined_types.key?(oid)

      @decoders[oid] = build(oid)
    end

    # The decoder for the type with oid in the binary format: the text
    # format's, or one for a type that needs decoding only in binary, like
    # text, uuid and enums. nil leaves values as binary Strings.
    def binary_decoder(oid)
      decoder(oid) || binary_only(oid)
    end

    # result with its values decoded, after looking up the types of its
    # columns that haven't been. encoding is the client encoding.
    def decode(result, encoding:)
      return result if result.fields.empty?

      look_up(result.fields.map(&:type_oid))
      RowDecoder.new(result.fields, self, encoding:).decode_result(result)
    end

    # Looks up the defined types among oids not seen before, and the types
    # they're built on, in pg_type.
    def look_up(oids)
      missing = unknown(oids)
      until missing.empty?
        rows = @session.query(LOOKUP_SQL, ["{#{missing.join(',')}}"]).rows
        missing.each { @defined_types[it] = nil }
        rows.each { add(*it) }
        missing = unknown(@defined_types.values.compact.flat_map { [it.base_type, it.element_type] })
      end
    end

    private

    # The lookup's values are decoded, as its own connection decodes types.
    def add(oid, base_type, delimiter, element_type, enum)
      @defined_types[oid] = DefinedType.new(base_type:, delimiter:, element_type:, enum:)
    end

    def build(oid)
      return Types::BuiltIn::DECODERS.fetch(Types::BuiltIn::TYPES[oid]).new if Types::BuiltIn::TYPES.key?(oid)
      return array(Types::BuiltIn::ARRAYS[oid]) if Types::BuiltIn::ARRAYS.key?(oid)

      defined(@defined_types[oid]) if oid >= FIRST_DEFINED_OID
    end

    def array(element_type, delimiter: ',')
      Types::Array.new(element: decoder(element_type), binary_element: binary_decoder(element_type), delimiter:)
    end

    def binary_only(oid)
      name = Types::BuiltIn::BINARY_ONLY[oid]
      return Types::BuiltIn::DECODERS.fetch(name).new if name

      type = @defined_types[oid]
      return if type.nil?
      return binary_decoder(type.base_type) if type.base_type.positive?

      Types::Text.new if type.enum
    end

    def defined(type)
      return if type.nil?
      return decoder(type.base_type) if type.base_type.positive?
      return unless type.element_type.positive?

      array(type.element_type, delimiter: type.delimiter)
    end

    def unknown(oids) = oids.uniq.select { it >= FIRST_DEFINED_OID && !@defined_types.key?(it) }
  end
end
