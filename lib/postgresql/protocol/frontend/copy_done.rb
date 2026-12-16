# frozen_string_literal: true

module PostgreSQL
  module Protocol
    module Frontend
      # The end of COPY FROM STDIN's data. The server then finishes the COPY.
      CopyDone = Data.define do
        def encode = Writer.new.to_message('c')
      end
    end
  end
end
