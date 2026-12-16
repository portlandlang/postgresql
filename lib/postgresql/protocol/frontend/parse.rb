# frozen_string_literal: true

module PostgreSQL
  module Protocol
    module Frontend
      # Prepares sql as a statement, named or unnamed (""), with $1, $2, …
      # for its parameters. parameter_types are type OIDs; any left out, or
      # 0, are for the server to infer.
      Parse = Data.define(:name, :sql, :parameter_types) do
        def initialize(sql:, name: '', parameter_types: []) = super

        def encode
          writer = Writer.new.cstring(name).cstring(sql).int16(parameter_types.size)
          parameter_types.each { writer.int32(it) }
          writer.to_message('P')
        end
      end
    end
  end
end
