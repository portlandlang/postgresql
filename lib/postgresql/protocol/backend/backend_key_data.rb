# frozen_string_literal: true

module PostgreSQL
  module Protocol
    module Backend
      # What a cancel request needs: the server process's ID and a secret key
      # (binary).
      BackendKeyData = Data.define(:process_id, :secret_key)
    end
  end
end
