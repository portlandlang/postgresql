# frozen_string_literal: true

RSpec.describe PostgreSQL::Connection, :server do
  describe '#cancel' do
    # Runs a long query on connection in a thread, cancels it, and returns
    # what the query raised.
    def cancel_long_query(connection)
      query = Thread.new do
        connection.query('select pg_sleep(10)')
      rescue PostgreSQL::ServerError => error
        error
      end
      sleep 0.1 until connection_waiting?(connection)
      connection.cancel
      query.value
    end

    # Whether the connection's server process is waiting in pg_sleep.
    def connection_waiting?(connection)
      sql = 'select 1 from pg_stat_activity where pid = $1 and wait_event = $2'
      PostgreSQL.connect(**server_options) { it.query(sql, connection.process_id, 'PgSleep').rows.any? }
    end

    it 'cancels the running query' do
      connection = described_class.new(**server_options)

      expect(cancel_long_query(connection)).to be_a(PostgreSQL::QueryCanceled)
    ensure
      connection&.close
    end

    it 'leaves the connection usable' do
      connection = described_class.new(**server_options)
      cancel_long_query(connection)

      expect(connection.query('select 1 as one').rows).to eq([['1']])
    ensure
      connection&.close
    end

    it 'cancels over TLS when the connection uses it' do
      connection = described_class.new(**server_options(sslmode: 'verify-full'))

      expect(cancel_long_query(connection)).to be_a(PostgreSQL::QueryCanceled)
    ensure
      connection&.close
    end

    it "cancels with protocol 3.2's longer key" do
      connection = described_class.new(**server_options(max_protocol_version: '3.2'))

      expect(cancel_long_query(connection)).to be_a(PostgreSQL::QueryCanceled)
    ensure
      connection&.close
    end

    it 'does nothing when no query is running' do
      connection = described_class.new(**server_options)
      connection.cancel

      expect(connection.query('select 1 as one').rows).to eq([['1']])
    ensure
      connection&.close
    end
  end
end
