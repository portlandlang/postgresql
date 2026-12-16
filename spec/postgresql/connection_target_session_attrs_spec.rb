# frozen_string_literal: true

# The throwaway server is a primary: it isn't in hot standby. Sessions for
# read_only_user are read-only.
RSpec.describe PostgreSQL::Connection, :server do
  def options(**) = server_options(host: '127.0.0.1,127.0.0.1', port: server.port, **)

  it 'connects to a primary for read-write' do
    PostgreSQL.connect(**options(target_session_attrs: 'read-write')) do |connection|
      expect(connection.query('select 1').rows).to eq([['1']])
    end
  end

  it 'passes over read-only sessions for read-write, and reports each' do
    expect { described_class.new(**options(target_session_attrs: 'read-write', user: server.read_only_user)) }
      .to raise_error(PostgreSQL::ConnectionError, /\A.*failed: session is read-only\n.*failed: session is read-only\z/)
  end

  it 'connects to a read-only session for read-only' do
    PostgreSQL.connect(**options(target_session_attrs: 'read-only', user: server.read_only_user)) do |connection|
      expect(connection.query('show default_transaction_read_only').rows).to eq([['on']])
    end
  end

  it 'passes over a server not in hot standby for standby' do
    expect { described_class.new(**options(target_session_attrs: 'standby')) }
      .to raise_error(PostgreSQL::ConnectionError, /failed: server is not in hot standby mode\z/)
  end

  it 'falls back to the primary for prefer-standby' do
    PostgreSQL.connect(**options(target_session_attrs: 'prefer-standby')) { expect(it.port).to eq(server.port) }
  end
end
