# frozen_string_literal: true

module PostgreSQL
  module Protocol
    module Frontend
      # A chunk of COPY FROM STDIN's data, sent as its bytes. Chunks needn't
      # line up with rows.
      CopyData = Data.define(:data) do
        def encode = Writer.new.bytes(data).to_message('d')
      end
    end
  end
end
