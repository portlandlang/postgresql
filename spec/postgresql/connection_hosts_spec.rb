# frozen_string_literal: true

RSpec.describe PostgreSQL::Connection, :server do
  # A port nothing listens on: one a listener had, then gave up.
  let(:closed_port) do
    listener = TCPServer.new('127.0.0.1', 0)
    listener.addr[1].tap { listener.close }
  end

  def options(**) = server_options(host: '127.0.0.1,127.0.0.1', connect_timeout: 2, **)

  it 'connects to the first host that answers, in order' do
    PostgreSQL.connect(**options(port: "#{closed_port},#{server.port}")) do |connection|
      expect(connection.query('select 1 as one').rows).to eq([['1']])
    end
  end

  it 'says which server it connected to' do
    PostgreSQL.connect(**options(port: "#{closed_port},#{server.port}")) do |connection|
      expect([connection.host, connection.port]).to eq(['127.0.0.1', server.port])
    end
  end

  it 'stops at the first host that answers' do
    PostgreSQL.connect(**options(port: "#{server.port},#{closed_port}")) { expect(it.port).to eq(server.port) }
  end

  it 'reports every failure when none answers' do
    expect { described_class.new(**options(port: "#{closed_port},#{closed_port}")) }
      .to raise_error(PostgreSQL::ConnectionError, /\A.*#{closed_port} failed.*\n.*#{closed_port} failed/)
  end

  it "doesn't try the next host when authentication fails, like libpq" do
    expect { described_class.new(**options(port: "#{server.port},#{server.port}", user: server.password_user)) }
      .to raise_error(PostgreSQL::AuthenticationError, /\A[^\n]*no password supplied\z/)
  end

  # Runs a long query on connection in a thread, cancels it, and returns
  # what the query raised.
  def cancel_long_query(connection)
    query = Thread.new do
      connection.query('select pg_sleep(10)')
    rescue PostgreSQL::ServerError => error
      error
    end
    sleep 0.5
    connection.cancel
    query.value
  end

  it 'cancels on the server it connected to' do
    connection = described_class.new(**options(port: "#{closed_port},#{server.port}"))

    expect(cancel_long_query(connection)).to be_a(PostgreSQL::QueryCanceled)
  ensure
    connection&.close
  end
end
