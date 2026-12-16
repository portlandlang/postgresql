# frozen_string_literal: true

module PostgreSQL
  module Protocol
    module Backend
      # A chunk of COPY TO STDOUT's data, as binary. The server sends a row
      # at a time.
      CopyData = Data.define(:data)
    end
  end
end
