# frozen_string_literal: true

module PostgreSQL
  module Protocol
    module Frontend
      # Abandons COPY FROM STDIN, with message saying why. The server rolls
      # it back and answers with an ErrorResponse.
      CopyFail = Data.define(:message) do
        def encode = Writer.new.cstring(message).to_message('f')
      end
    end
  end
end
