# frozen_string_literal: true

module PostgreSQL
  module Protocol
    module Frontend
      # A password, in answer to AuthenticationCleartextPassword.
      PasswordMessage = Data.define(:password) do
        def encode = Writer.new.cstring(password).to_message('p')
      end
    end
  end
end
