# frozen_string_literal: true

module PostgreSQL
  module Protocol
    module Frontend
      # Asks the server to switch to TLS, before StartupMessage. The server
      # answers with one byte, not a message: "S" to start the TLS handshake,
      # "N" to carry on unencrypted.
      SSLRequest = Data.define do
        def encode = Writer.new.int32(SSL_REQUEST_CODE).to_message
      end
    end
  end
end
