# frozen_string_literal: true

require_relative 'comparing'
require_relative 'server_options'

# Connecting: plain, with SCRAM-SHA-256, and with TLS.
class ConnectBenchmarks
  include Comparing

  def initialize(server)
    @server = server
    @options = ServerOptions.new(server)
  end

  def run
    connect('connect')
    connect('connect with SCRAM-SHA-256', password: @server.password, user: @server.scram_user)
    connect('connect with TLS', sslmode: 'require')
  end

  private

  def connect(title, **overrides)
    pg_options = @options.pg(**overrides)
    postgresql_options = @options.postgresql(**overrides)
    compare(title) do |benchmark|
      benchmark.report('pg') { PG.connect(**pg_options).close }
      benchmark.report('postgresql') { PostgreSQL::Connection.new(**postgresql_options).close }
    end
  end
end
