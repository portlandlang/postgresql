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

    # Runs a long query in one task, cancels it from another, and returns
    # what the query raised.
    def cancel_from_another_task(connection)
      Async do |task|
        query = task.async { connection.query('select pg_sleep(10)') }
        sleep 0.5
        connection.cancel
        query.wait
      rescue PostgreSQL::ServerError => error
        error
      end.wait
    end

    it 'cancels a query from another task' do
      error = PostgreSQL.connect(**server_options) { cancel_from_another_task(it) }

      expect(error).to be_a(PostgreSQL::QueryCanceled)
    end

    # Waits for a notification on one connection while another task sends
    # it on another.
    def notify_from_another_task
      Async do |task|
        PostgreSQL.connect(**server_options) do |listener|
          listener.query('listen things')
          task.async { PostgreSQL.connect(**server_options) { it.query("notify things, 'hello'") } }
          listener.wait_for_notification(timeout: 5)
        end
      end.wait
    end

    it 'waits for notifications without blocking other tasks' do
      expect(notify_from_another_task).to have_attributes(channel: 'things', payload: 'hello')
    end

    it 'fetches rows in batches' do
      sql = 'select n from generate_series(1, $1::integer) as n'
      rows = Async { PostgreSQL.connect(**server_options) { it.each_row(sql, 5, batch_size: 2).to_a } }.wait

      expect(rows.size).to eq(5)
    end
  end
end
