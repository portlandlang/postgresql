# frozen_string_literal: true

module PostgreSQL
  module Protocol
    module Backend
      # One row of a result. Each value is a binary String in the column's
      # format, or nil for NULL.
      DataRow = Data.define(:values)
    end
  end
end
