# frozen_string_literal: true

require 'securerandom'

module PostgreSQL
  # One SCRAM-SHA-256 exchange (RFC 5802, RFC 7677), with or without channel
  # binding. It builds the client's messages and checks the server's; sending
  # and receiving them is up to the caller.
  #
  # PostgreSQL ignores the SCRAM user name in favour of the startup user, so
  # it's empty, as libpq sends it.
  class SCRAM
    MECHANISM = 'SCRAM-SHA-256'

    # The mechanism with channel binding (RFC 5802, section 6).
    MECHANISM_PLUS = 'SCRAM-SHA-256-PLUS'

    # GS2 headers: the client doesn't support channel binding; it does, but
    # thinks the server doesn't; and it binds with tls-server-end-point
    # (RFC 5929), the binding PostgreSQL supports.
    NO_CHANNEL_BINDING     = 'n,,'
    CHANNEL_BINDING_UNUSED = 'y,,'
    TLS_SERVER_END_POINT   = 'p=tls-server-end-point,,'

    # libpq's nonce length, in random bytes before base64.
    NONCE_LENGTH = 18

    # With TLS_SERVER_END_POINT as gs2_header, channel_binding_data is the
    # hash of the server's certificate (see TLSServerEndPoint).
    def initialize(password:, # rubocop:disable Metrics/ParameterLists
                   channel_binding_data: '',
                   crypto: PostgreSQL.crypto,
                   gs2_header: NO_CHANNEL_BINDING,
                   nonce: SecureRandom.base64(NONCE_LENGTH),
                   user: '')
      @password = SASLprep.new.prepare(password)
      @channel_binding = gs2_header.b + channel_binding_data.b
      @crypto = crypto
      @gs2_header = gs2_header
      @client_nonce = nonce
      @user = user
    end

    def client_first_message = "#{@gs2_header}#{client_first_message_bare}"

    # The client-final-message, with the proof that we know the password.
    # Checks that the server's nonce extends ours.
    def client_final_message(server_first_message)
      nonce, encoded_salt, iteration_count = attributes(server_first_message, names: %w[r s i])
      check_nonce(nonce)
      salted_password = @crypto.pbkdf2_hmac_sha256(password: @password,
                                                   salt: salt(encoded_salt),
                                                   iterations: iterations(iteration_count))
      without_proof = "c=#{base64(@channel_binding)},r=#{nonce}"
      @auth_message = [client_first_message_bare, server_first_message, without_proof].join(',')
      @server_key = hmac(salted_password, 'Server Key')
      "#{without_proof},p=#{base64(client_proof(salted_password))}"
    end

    # Checks the server-final-message, in which the server proves it knows the
    # password too. Raises if it doesn't.
    def verify(server_final_message)
      raise ProtocolError, 'invalid SCRAM exchange state' unless @auth_message

      error = server_final_message[/\Ae=(.*)\z/, 1]
      raise AuthenticationError, "error received from server in SCRAM exchange: #{error}" if error

      signature = server_signature(*attributes(server_final_message, names: %w[v]))
      expected = hmac(@server_key, @auth_message)
      return if @crypto.secure_compare(expected, signature)

      raise AuthenticationError, 'incorrect server signature'
    end

    private

    # The values of the named attributes, which must come in that order and
    # be all there is.
    def attributes(message, names:)
      parts = message.split(',', -1)
      raise ProtocolError, 'malformed SCRAM message (garbage at end of message)' if parts.size > names.size

      names.zip(parts).map do |name, part|
        prefix = "#{name}="
        raise ProtocolError, "malformed SCRAM message (attribute \"#{name}\" expected)" unless part&.start_with?(prefix)

        part.delete_prefix(prefix)
      end
    end

    def base64(bytes) = [bytes].pack('m0')

    def check_nonce(nonce)
      return if nonce.length > @client_nonce.length && nonce.start_with?(@client_nonce)

      raise AuthenticationError, 'invalid SCRAM response (nonce mismatch)'
    end

    def client_first_message_bare = "n=#{@user},r=#{@client_nonce}"

    def client_proof(salted_password)
      client_key = hmac(salted_password, 'Client Key')
      client_signature = hmac(@crypto.sha256(client_key), @auth_message)
      proof = client_key.bytes.zip(client_signature.bytes).map { |key_byte, signature_byte| key_byte ^ signature_byte }
      proof.pack('C*')
    end

    def hmac(key, data) = @crypto.hmac_sha256(key:, data:)

    def iterations(count)
      iterations = Integer(count, 10, exception: false)
      raise ProtocolError, 'malformed SCRAM message (invalid iteration count)' unless iterations&.positive?

      iterations
    end

    def salt(encoded)
      encoded.unpack1('m0')
    rescue ArgumentError
      raise ProtocolError, 'malformed SCRAM message (invalid salt)'
    end

    def server_signature(encoded)
      signature = encoded.unpack1('m0')
      return signature if signature.bytesize == OpenSSLCrypto::SHA256_LENGTH

      raise ProtocolError, 'malformed SCRAM message (invalid server signature)'
    rescue ArgumentError
      raise ProtocolError, 'malformed SCRAM message (invalid server signature)'
    end
  end
end
