# frozen_string_literal: true

module PostgreSQL
  # Answers the server's authentication requests during startup, from the
  # connection's settings. One per connection attempt, since some methods
  # take several steps.
  class Authenticator
    attr_reader :settings

    def initialize(settings)
      @settings = settings
    end

    # The frontend message that answers request, or nil when there's nothing
    # to send.
    def response_to(request)
      case request
      when Protocol::Backend::AuthenticationCleartextPassword then Protocol::Frontend::PasswordMessage.new(password:)
      when Protocol::Backend::AuthenticationOk                then nil
      else raise ProtocolError, "unexpected #{request.class.name} during authentication"
      end
    end

    private

    # libpq's wording: "fe_sendauth: no password supplied".
    def password
      settings.password || raise(ConnectionError, "connection to #{settings.address} failed: no password supplied")
    end
  end
end
