# frozen_string_literal: true

module PostgreSQL
  # Whether and how SCRAM is bound to the TLS connection
  # (SCRAM-SHA-256-PLUS, with tls-server-end-point), as the channel_binding
  # setting says. With "require", it refuses any authentication that isn't
  # bound, in libpq's words.
  class ChannelBinding
    # server_certificate is the server's TLS certificate, or nil without
    # TLS.
    def initialize(settings, server_certificate: nil)
      @settings = settings
      @server_certificate = server_certificate
    end

    # The server accepted the connection. bound says whether SCRAM was bound
    # to the TLS connection.
    def check_accepted(bound:)
      return if bound || !required?

      raise failure('channel binding required, but server authenticated client without channel binding')
    end

    # The server asked for a password, which can't be bound.
    def check_password_request
      raise failure("channel binding required but not supported by server's authentication request") if required?
    end

    # The SASL mechanism to use, from those the server offers, and SCRAM's
    # gs2_header and channel_binding_data.
    def scram_options(mechanisms)
      return bound_options if possible? && mechanisms.include?(SCRAM::MECHANISM_PLUS)

      check_unbound
      unless mechanisms.include?(SCRAM::MECHANISM)
        raise failure("none of the server's SASL authentication mechanisms are supported")
      end

      gs2_header = possible? ? SCRAM::CHANNEL_BINDING_UNUSED : SCRAM::NO_CHANNEL_BINDING
      { mechanism: SCRAM::MECHANISM, gs2_header: }
    end

    private

    def bound_options
      {
        mechanism: SCRAM::MECHANISM_PLUS,
        gs2_header: SCRAM::TLS_SERVER_END_POINT,
        channel_binding_data: TLSServerEndPoint.new(@server_certificate).data
      }
    end

    def check_unbound
      return unless required?
      raise failure('channel binding is required, but SSL not in use') unless @server_certificate

      raise failure('channel binding is required, but server did not offer an authentication method ' \
                    'that supports channel binding')
    end

    def failure(reason) = AuthenticationError.new("connection to #{@settings.address} failed: #{reason}")

    def possible? = !@server_certificate.nil? && @settings.channel_binding != 'disable'

    def required? = @settings.channel_binding == 'require'
  end
end
