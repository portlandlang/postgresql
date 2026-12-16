# frozen_string_literal: true

module PostgreSQL
  module Protocol
    module Backend
      # The query had no statements in it, in place of CommandComplete.
      EmptyQueryResponse = Data.define
    end
  end
end
