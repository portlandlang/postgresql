# frozen_string_literal: true

module PostgreSQL
  # Answers the server's authentication requests during startup, from the
  # connection's settings. One per connection attempt, since some methods
  # take several steps.
  class Authenticator
    attr_reader :settings

    # server_certificate is the server's TLS certificate, for channel
    # binding, or nil without TLS.
    def initialize(settings, crypto: PostgreSQL.crypto, server_certificate: nil)
      @settings = settings
      @crypto = crypto
      @channel_binding = ChannelBinding.new(settings, server_certificate:)
    end

    # The frontend message that answers request, or nil when there's nothing
    # to send.
    def response_to(request)
      case request
      when Protocol::Backend::AuthenticationCleartextPassword then cleartext_password
      when Protocol::Backend::AuthenticationMD5Password       then md5_password(request.salt)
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
      if @scram && !@scram_verified
        raise AuthenticationError, "connection to #{settings.address} failed: " \
                                   'server accepted the connection before SCRAM finished'
      end

      @channel_binding.check_accepted(bound: @mechanism == SCRAM::MECHANISM_PLUS)
    end

    def cleartext_password
      @channel_binding.check_password_request
      Protocol::Frontend::PasswordMessage.new(password:)
    end

    def continue_sasl(data) = Protocol::Frontend::SASLResponse.new(data: scram.client_final_message(data))

    def finish_sasl(data)
      scram.verify(data)
      @scram_verified = true
      nil
    end

    def md5_hex(bytes) = @crypto.md5(bytes).unpack1('H*')

    # "md5", then the hex MD5 of: the hex MD5 of the password then the user
    # name, then the salt. As libpq's pg_md5_encrypt does, on bytes.
    def md5_password(salt)
      @channel_binding.check_password_request
      inner = md5_hex(password.b + settings.user.b)
      Protocol::Frontend::PasswordMessage.new(password: "md5#{md5_hex(inner + salt)}")
    end

    # The password given, or else the one in the password file. libpq's
    # wording without either: "fe_sendauth: no password supplied".
    def password
      settings.password || password_from_file ||
        raise(AuthenticationError, "connection to #{settings.address} failed: no password supplied")
    end

    def password_from_file
      PasswordFile.new(settings.passfile).password_for(host: settings.host, port: settings.port,
                                                       database: settings.database, user: settings.user)
    end

    def scram = @scram || raise(ProtocolError, 'SASL step before SASL authentication started')

    # SCRAM-SHA-256-PLUS when it can be bound to the TLS connection, else
    # SCRAM-SHA-256.
    def start_sasl(mechanisms)
      options = @channel_binding.scram_options(mechanisms)
      @mechanism = options[:mechanism]
      @scram = SCRAM.new(password:, crypto: @crypto, **options.except(:mechanism))
      Protocol::Frontend::SASLInitialResponse.new(mechanism: @mechanism, data: @scram.client_first_message)
    end
  end
end
