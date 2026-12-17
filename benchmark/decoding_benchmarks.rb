# frozen_string_literal: true

require_relative 'comparing'
require_relative 'server_options'

# Decoding values by type: pg's BasicTypeMapForResults against this gem's
# decode_types, on rows with a column of each of the common types.
class DecodingBenchmarks
  include Comparing

  SQL = <<~SQL
    select i as integer,
           i * 1.5 as float,
           i * 1.25::numeric as numeric,
           i % 2 = 0 as boolean,
           date '2026-01-01' + i as date,
           timestamptz '2026-01-01 00:00:00+00' + i * interval '1 minute' as timestamptz,
           array[i, i + 1] as integers,
           jsonb_build_object('id', i, 'tags', jsonb_build_array('a', 'b')) as jsonb
    from generate_series(1, 1000) as i
  SQL

  def initialize(server)
    @options = ServerOptions.new(server)
  end

  # Only types pg's BasicTypeMapForResults decodes in binary, too.
  BINARY_SQL = <<~SQL
    select i as integer,
           i * 1.5 as float,
           i % 2 = 0 as boolean,
           date '2026-01-01' + i as date,
           timestamptz '2026-01-01 00:00:00+00' + i * interval '1 minute' as timestamptz,
           'row ' || i as text
    from generate_series(1, 1000) as i
  SQL

  def run
    @pg_connection = PG.connect(**@options.pg)
    @pg_connection.type_map_for_results = PG::BasicTypeMapForResults.new(@pg_connection)
    @connection = PostgreSQL::Connection.new(**@options.postgresql, decode_types: true)
    text
    binary
  ensure
    @pg_connection&.close
    @connection&.close
  end

  private

  def text
    compare('1,000 rows of 8 columns, decoded by type') do |benchmark|
      benchmark.report('pg') { @pg_connection.exec(SQL).values }
      benchmark.report('postgresql') { @connection.query(SQL).rows }
    end
  end

  def binary
    compare('1,000 rows of 6 columns, text and binary, decoded by type') do |benchmark|
      benchmark.report('pg, text') { @pg_connection.exec_params(BINARY_SQL, [], 0).values }
      benchmark.report('pg, binary') { @pg_connection.exec_params(BINARY_SQL, [], 1).values }
      benchmark.report('postgresql, text') { @connection.query(BINARY_SQL).rows }
      benchmark.report('postgresql, binary') { @connection.query(BINARY_SQL, result_format: :binary).rows }
    end
  end
end
