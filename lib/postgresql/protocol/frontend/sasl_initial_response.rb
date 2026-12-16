# frozen_string_literal: true

module PostgreSQL
  module Protocol
    module Frontend
      # Starts a SASL exchange with the chosen mechanism and its first data
      # (for SCRAM, the client-first-message).
      SASLInitialResponse = Data.define(:mechanism, :data) do
        def encode = Writer.new.cstring(mechanism).int32(data.bytesize).bytes(data).to_message('p')
      end
    end
  end
end
