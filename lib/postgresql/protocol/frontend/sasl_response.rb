# frozen_string_literal: true

module PostgreSQL
  module Protocol
    module Frontend
      # A step of a SASL exchange: the mechanism's data for the server (for
      # SCRAM, the client-final-message).
      SASLResponse = Data.define(:data) do
        def encode = Writer.new.bytes(data).to_message('p')
      end
    end
  end
end
