# frozen_string_literal: true

module PostgreSQL
  module Protocol
    module Backend
      # The server wants the password hashed with MD5, the user name and this
      # 4-byte salt. Deprecated in PostgreSQL 18.
      AuthenticationMD5Password = Data.define(:salt) do
        include Authentication
      end
    end
  end
end
