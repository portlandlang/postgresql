# frozen_string_literal: true

module PostgreSQL
  module Protocol
    module Backend
      # The columns of the rows that follow, as FieldDescriptions.
      RowDescription = Data.define(:fields)
    end
  end
end
