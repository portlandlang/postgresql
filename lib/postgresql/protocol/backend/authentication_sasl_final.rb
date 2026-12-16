# frozen_string_literal: true

module PostgreSQL
  module Protocol
    module Backend
      # The end of a SASL exchange: the mechanism's last data for the client
      # (for SCRAM, the server-final-message).
      AuthenticationSASLFinal = Data.define(:data) do
        include Authentication
      end
    end
  end
end
