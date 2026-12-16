# frozen_string_literal: true

module PostgreSQL
  # Tries the servers the settings list, in order, as libpq does, and
  # connects to the first that can be. A server that can't be reached, or
  # isn't accepting connections yet (CannotConnectNow), is passed over; a
  # failed login (AuthenticationError, or a ServerError) is raised at once.
  class ServerSelector
    def initialize(settings)
      @settings = settings
    end

    # The Connector, connected. Raises the error if there's one server, or
    # a ConnectionError with every server's error, a line each, if none
    # could be connected to.
    def connect
      errors = []
      @settings.servers.each do |server|
        return Connector.new(settings_for(server)).connect
      rescue AuthenticationError
        raise
      rescue ConnectionError, CannotConnectNow => error
        errors << error
      end
      raise errors.first if errors.one?

      raise ConnectionError, errors.map(&:message).join("\n")
    end

    private

    def settings_for(server) = @settings.servers.one? ? @settings : @settings.for_server(server)
  end
end
