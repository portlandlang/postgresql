# frozen_string_literal: true

module PostgreSQL
  module Protocol
    # Decodes an Authentication message's payload: which authentication
    # request it is, and what comes with it.
    class AuthenticationRequest
      # encoding is for the SASL mechanism names.
      def initialize(encoding:)
        @encoding = encoding
      end

      def decode(payload)
        request = payload.int32
        case request
        when 0  then Backend::AuthenticationOk.new
        when 3  then Backend::AuthenticationCleartextPassword.new
        when 5  then Backend::AuthenticationMD5Password.new(salt: payload.bytes(4))
        when 10 then Backend::AuthenticationSASL.new(mechanisms: sasl_mechanisms(payload))
        when 11 then Backend::AuthenticationSASLContinue.new(data: payload.rest)
        when 12 then Backend::AuthenticationSASLFinal.new(data: payload.rest)
        else raise ProtocolError, "unsupported authentication request: #{request}"
        end
      end

      private

      # Names, each null-terminated, then an empty one.
      def sasl_mechanisms(payload)
        mechanisms = []
        while (mechanism = payload.cstring.force_encoding(@encoding)) != ''
          mechanisms << mechanism
        end
        mechanisms
      end
    end
  end
end
