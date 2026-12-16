# frozen_string_literal: true

# Connection options for pg and for this gem, the same for both: over TCP to
# a ThrowawayServer, without TLS unless asked, and with a password file that
# isn't there, so a developer's own isn't read.
class ServerOptions
  def initialize(server)
    @server = server
  end

  def pg(**overrides)
    {
      dbname: @server.database,
      host: @server.host,
      passfile:,
      port: @server.port,
      sslmode: 'disable',
      user: @server.user,
      **overrides
    }
  end

  def postgresql(**overrides)
    {
      database: @server.database,
      host: @server.host,
      passfile:,
      port: @server.port,
      sslmode: 'disable',
      user: @server.user,
      **overrides
    }
  end

  private

  def passfile = File.join(@server.directory, 'no-pgpass')
end
