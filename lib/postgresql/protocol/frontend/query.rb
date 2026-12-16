# frozen_string_literal: true

module PostgreSQL
  module Protocol
    module Frontend
      # A simple query: one or more SQL statements, run with no parameters.
      Query = Data.define(:sql) do
        def encode = Writer.new.cstring(sql).to_message('Q')
      end
    end
  end
end
