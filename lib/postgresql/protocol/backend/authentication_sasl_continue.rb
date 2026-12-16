# frozen_string_literal: true

module PostgreSQL
  module Protocol
    module Backend
      # A step of a SASL exchange: the mechanism's data for the client (for
      # SCRAM, the server-first-message).
      AuthenticationSASLContinue = Data.define(:data) do
        include Authentication
      end
    end
  end
end
