# frozen_string_literal: true

module PostgreSQL
  module Protocol
    module Frontend
      # Asks the server to cancel the query a server process is running. It
      # goes on a new connection, in place of StartupMessage, with the
      # process ID and secret key from that process's BackendKeyData. The
      # server answers nothing, and closes the connection.
      CancelRequest = Data.define(:process_id, :secret_key) do
        def encode = Writer.new.int32(CANCEL_REQUEST_CODE).int32(process_id).bytes(secret_key).to_message
      end
    end
  end
end
