# frozen_string_literal: true

module PostgreSQL
  module Types
    # The built-in types that TypeRegistry decodes, by OID. Built-in OIDs are
    # the same in every PostgreSQL database.
    module BuiltIn
      # The built-in types with a decoder, by OID, and their names.
      TYPES = {
        16 => 'bool',
        17 => 'bytea',
        20 => 'int8',
        21 => 'int2',
        23 => 'int4',
        26 => 'oid',
        114 => 'json',
        700 => 'float4',
        701 => 'float8',
        1082 => 'date',
        1114 => 'timestamp',
        1184 => 'timestamptz',
        1700 => 'numeric',
        3802 => 'jsonb'
      }.freeze

      # The built-in array types decoded as Arrays, by OID, and their element
      # types' OIDs: those of the types above, and of text types, whose
      # elements stay Strings.
      ARRAYS = {
        199 => 114,
        1000 => 16,
        1001 => 17,
        1003 => 19,
        1005 => 21,
        1007 => 23,
        1009 => 25,
        1014 => 1042,
        1015 => 1043,
        1016 => 20,
        1021 => 700,
        1022 => 701,
        1028 => 26,
        1115 => 1114,
        1182 => 1082,
        1185 => 1184,
        1231 => 1700,
        2951 => 2950,
        3807 => 3802
      }.freeze

      # The built-in types that need decoding only in binary, by OID, and
      # their names: in text, they're Strings as they are.
      BINARY_ONLY = {
        18 => 'char',
        19 => 'name',
        25 => 'text',
        1042 => 'bpchar',
        1043 => 'varchar',
        2950 => 'uuid'
      }.freeze

      # The decoder for each of the types above, by name.
      DECODERS = {
        'bool' => Boolean,
        'bpchar' => Text,
        'bytea' => Bytea,
        'char' => Text,
        'date' => Date,
        'float4' => Float,
        'float8' => Float,
        'int2' => Integer,
        'int4' => Integer,
        'int8' => Integer,
        'json' => JSON,
        'jsonb' => Jsonb,
        'name' => Text,
        'numeric' => Numeric,
        'oid' => Oid,
        'text' => Text,
        'timestamp' => Timestamp,
        'timestamptz' => TimestampWithTimeZone,
        'uuid' => Uuid,
        'varchar' => Text
      }.freeze

      # OIDs from here up are for objects made after initdb, PostgreSQL's
      # FirstNormalObjectId. Anything below is built in.
      FIRST_DEFINED_OID = 16_384
    end
  end
end
