# frozen_string_literal: true

module PostgreSQL
  # Answers the server's authentication requests during startup, from the
  # connection's settings. One per connection attempt, since some methods
  # take several steps.
  class Authenticator
    attr_reader :settings

    def initialize(settings, crypto: PostgreSQL.crypto)
      @settings = settings
      @crypto = crypto
    end

    # The frontend message that answers request, or nil when there's nothing
    # to send.
    def response_to(request)
      case request
      when Protocol::Backend::AuthenticationCleartextPassword then Protocol::Frontend::PasswordMessage.new(password:)
      when Protocol::Backend::AuthenticationOk                then accepted
      when Protocol::Backend::AuthenticationSASL              then start_sasl(request.mechanisms)
      when Protocol::Backend::AuthenticationSASLContinue      then continue_sasl(request.data)
      when Protocol::Backend::AuthenticationSASLFinal         then finish_sasl(request.data)
      else raise ProtocolError, "unexpected #{request.class.name} during authentication"
      end
    end

    private

    # SCRAM is mutual: the server has to prove it knows the password too,
    # before it accepts the connection. Otherwise the server could be
    # anyone.
    def accepted
      return if @scram.nil? || @scram_verified

      raise ConnectionError, "connection to #{settings.address} failed: " \
                             'server accepted the connection before SCRAM finished'
    end

    def continue_sasl(data) = Protocol::Frontend::SASLResponse.new(data: scram.client_final_message(data))

    def finish_sasl(data)
      scram.verify(data)
      @scram_verified = true
      nil
    end

    # libpq's wording: "fe_sendauth: no password supplied".
    def password
      settings.password || raise(ConnectionError, "connection to #{settings.address} failed: no password supplied")
    end

    def scram = @scram || raise(ProtocolError, 'SASL step before SASL authentication started')

    # SCRAM-SHA-256-PLUS (channel binding) needs TLS, so it's not offered.
    def start_sasl(mechanisms)
      unless mechanisms.include?(SCRAM::MECHANISM)
        raise ConnectionError, "connection to #{settings.address} failed: " \
                               "none of the server's SASL authentication mechanisms are supported"
      end

      @scram = SCRAM.new(password:, crypto: @crypto)
      Protocol::Frontend::SASLInitialResponse.new(mechanism: SCRAM::MECHANISM, data: @scram.client_first_message)
    end
  end
end
