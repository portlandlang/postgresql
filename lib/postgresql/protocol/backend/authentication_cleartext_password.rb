# frozen_string_literal: true

module PostgreSQL
  module Protocol
    module Backend
      # The server wants the password, as it is.
      AuthenticationCleartextPassword = Data.define do
        include Authentication
      end
    end
  end
end
