# frozen_string_literal: true

# For specs tagged :server. They share one ThrowawayServer, started before the
# first of them runs and removed after the last.
module ServerHelpers
  def server = RSpec.configuration.throwaway_server

  # Connection options for the throwaway server, with any overrides. Its
  # certificate authority stands in for ~/.postgresql/root.crt, and a
  # password file that isn't there for ~/.pgpass, so a developer's own
  # don't change what specs do, or get read.
  def server_options(**overrides)
    {
      host: server.host,
      port: server.port,
      user: server.user,
      database: server.database,
      passfile: File.join(server.directory, 'no-pgpass'),
      sslrootcert: server.certificates.authority_path,
      **overrides
    }
  end

  def server_url = "postgresql://#{server.user}@#{server.host}:#{server.port}/#{server.database}"
end
