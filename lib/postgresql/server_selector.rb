# frozen_string_literal: true

module PostgreSQL
  # Tries the servers the settings list, in order, as libpq does, and
  # connects to the first that can be. A server that can't be reached, or
  # isn't accepting connections yet (CannotConnectNow), is passed over; a
  # failed login (AuthenticationError, or a ServerError) is raised at once.
  #
  # A server whose session isn't the kind target_session_attrs asks for is
  # passed over too. For prefer-standby, every server is tried for a
  # standby first, then for any session.
  class ServerSelector
    def initialize(settings)
      @settings = settings
    end

    # The Connector, connected. Raises the error if there's one attempt, or
    # a ConnectionError with every attempt's error, a line each, if none
    # could be connected to.
    def connect
      errors = []
      attempts.each do |target, server|
        return attempt(server, target)
      rescue AuthenticationError
        raise
      rescue ConnectionError, CannotConnectNow => error
        errors << error
      end
      raise errors.first if errors.one?

      raise ConnectionError, errors.map(&:message).join("\n")
    end

    private

    # Each TargetSessionAttrs pass, with each server.
    def attempts = TargetSessionAttrs.new(@settings.target_session_attrs).passes.product(@settings.servers)

    # The Connector for server, connected, if its session matches target.
    def attempt(server, target)
      connector = Connector.new(settings_for(server)).connect
      mismatch = target.mismatch(connector.channel.parameters)
      return connector unless mismatch

      connector.channel.close
      raise ConnectionError, "connection to #{connector.settings.address} failed: #{mismatch}"
    end

    def settings_for(server) = @settings.servers.one? ? @settings : @settings.for_server(server)
  end
end
