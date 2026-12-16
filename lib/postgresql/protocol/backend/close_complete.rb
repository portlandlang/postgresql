# frozen_string_literal: true

module PostgreSQL
  module Protocol
    module Backend
      # The server closed the statement or portal in a Close.
      CloseComplete = Data.define
    end
  end
end
