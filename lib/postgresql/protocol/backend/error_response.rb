# frozen_string_literal: true

module PostgreSQL
  module Protocol
    module Backend
      # The server reports an error. fields is a Hash by name: :severity,
      # :code (the SQLSTATE), :message, and when present :detail, :hint,
      # :position, :where, :schema_name, :table_name, :column_name,
      # :data_type_name, :constraint_name, :file, :line, :routine, and others.
      ErrorResponse = Data.define(:fields)
    end
  end
end
