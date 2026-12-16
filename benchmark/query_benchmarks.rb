# frozen_string_literal: true

require_relative 'comparing'
require_relative 'server_options'

# Queries on one connection each: simple, with a parameter, prepared, and
# with a large result. Values are strings in both; neither decodes types.
class QueryBenchmarks
  include Comparing

  LARGE_RESULT_SQL = "select i, 'row ' || i as label, now() as at from generate_series(1, 10000) as i"
  PLUS_ONE_SQL = 'select $1::int + 1'

  def initialize(server)
    @options = ServerOptions.new(server)
  end

  def run
    @pg_connection = PG.connect(**@options.pg)
    @connection = PostgreSQL::Connection.new(**@options.postgresql)
    simple_query
    parameterized_query
    prepared_query
    large_result
  ensure
    @pg_connection&.close
    @connection&.close
  end

  private

  def simple_query
    compare('select 1') do |benchmark|
      benchmark.report('pg') { @pg_connection.exec('select 1').values }
      benchmark.report('postgresql') { @connection.query('select 1').rows }
    end
  end

  def parameterized_query
    compare('select $1::int + 1, with a parameter') do |benchmark|
      benchmark.report('pg') { @pg_connection.exec_params(PLUS_ONE_SQL, [41]).values }
      benchmark.report('postgresql') { @connection.query(PLUS_ONE_SQL, 41).rows }
    end
  end

  def prepared_query
    @pg_connection.prepare('plus_one', PLUS_ONE_SQL)
    statement = @connection.prepare(PLUS_ONE_SQL)
    compare('a prepared select $1::int + 1') do |benchmark|
      benchmark.report('pg') { @pg_connection.exec_prepared('plus_one', [41]).values }
      benchmark.report('postgresql') { statement.query(41).rows }
    end
  end

  def large_result
    compare('10,000 rows of 3 columns') do |benchmark|
      benchmark.report('pg') { @pg_connection.exec(LARGE_RESULT_SQL).values }
      benchmark.report('postgresql') { @connection.query(LARGE_RESULT_SQL).rows }
    end
  end
end
