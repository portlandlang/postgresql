# frozen_string_literal: true

module PostgreSQL
  module Protocol
    module Backend
      # The server wants SASL authentication, with one of these mechanisms
      # (e.g. "SCRAM-SHA-256"), in its order of preference.
      AuthenticationSASL = Data.define(:mechanisms) do
        include Authentication
      end
    end
  end
end
