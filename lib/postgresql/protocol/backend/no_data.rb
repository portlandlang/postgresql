# frozen_string_literal: true

module PostgreSQL
  module Protocol
    module Backend
      # What was described returns no rows, so there's no RowDescription.
      NoData = Data.define
    end
  end
end
