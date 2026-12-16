# frozen_string_literal: true

module PostgreSQL
  module Protocol
    module Backend
      # The end of COPY TO STDOUT's data.
      CopyDone = Data.define
    end
  end
end
