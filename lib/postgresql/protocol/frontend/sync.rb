# frozen_string_literal: true

module PostgreSQL
  module Protocol
    module Frontend
      # Ends a run of extended query messages. The server commits or rolls
      # back the implicit transaction, if any, and answers with
      # ReadyForQuery. After an error, it skips everything up to here.
      Sync = Data.define do
        def encode = Writer.new.to_message('S')
      end
    end
  end
end
