# frozen_string_literal: true

module PostgreSQL
  module Protocol
    module Backend
      # One column of a RowDescription.
      #
      # - table_oid and column_number: where the column comes from, or 0 when
      #   it isn't a table column
      # - type_oid: the column's data type (pg_type.oid)
      # - type_size: pg_type.typlen; negative for variable-length types
      # - type_modifier: pg_attribute.atttypmod, e.g. a varchar's length; -1
      #   when there is none
      # - format: :text or :binary
      FieldDescription = Data.define(
        :name,
        :table_oid,
        :column_number,
        :type_oid,
        :type_size,
        :type_modifier,
        :format
      )
    end
  end
end
