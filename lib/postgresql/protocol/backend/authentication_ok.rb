# frozen_string_literal: true

module PostgreSQL
  module Protocol
    module Backend
      # The server accepted the connection's authentication.
      AuthenticationOk = Data.define do
        include Authentication
      end
    end
  end
end
