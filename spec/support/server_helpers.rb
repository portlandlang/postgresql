# frozen_string_literal: true

# For specs tagged :server. They share one ThrowawayServer, started before the
# first of them runs and removed after the last.
module ServerHelpers
  def server = RSpec.configuration.throwaway_server

  # Connection options for the throwaway server, with any overrides.
  def server_options(**overrides)
    { host: server.host, port: server.port, user: server.user, database: server.database, **overrides }
  end

  def server_url = "postgresql://#{server.user}@#{server.host}:#{server.port}/#{server.database}"
end
