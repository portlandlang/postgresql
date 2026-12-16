# frozen_string_literal: true

require 'async'

RSpec.describe PostgreSQL::Connection, :server do
  describe 'inside a Fiber scheduler' do
    def elapsed
      started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      yield
      Process.clock_gettime(Process::CLOCK_MONOTONIC) - started
    end

    # Three connections that each wait half a second on the server.
    def sleep_on_three_connections
      Async do |task|
        tasks = Array.new(3) do
          task.async { PostgreSQL.connect(**server_options) { it.query('select pg_sleep(0.5)') } }
        end
        tasks.each(&:wait)
      end
    end

    it 'runs queries on separate connections at the same time' do
      expect(elapsed { sleep_on_three_connections }).to be < 1.0
    end

    it 'connects with TLS' do
      ssl = Async { PostgreSQL.connect(**server_options(sslmode: 'verify-full'), &:ssl?) }.wait

      expect(ssl).to be(true)
    end

    it 'returns the same results as without one' do
      rows = Async { PostgreSQL.connect(**server_options) { it.query('select 1 as one').to_a } }.wait

      expect(rows).to eq([{ 'one' => '1' }])
    end

    it 'fetches rows in batches' do
      sql = 'select n from generate_series(1, $1::integer) as n'
      rows = Async { PostgreSQL.connect(**server_options) { it.each_row(sql, 5, batch_size: 2).to_a } }.wait

      expect(rows.size).to eq(5)
    end
  end
end
