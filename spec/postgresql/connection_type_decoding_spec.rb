# frozen_string_literal: true

RSpec.describe PostgreSQL::Connection, :server do
  def connect(**, &) = PostgreSQL.connect(**server_options(decode_types: true, **), &)

  def value(sql, *params) = connect { it.query(sql, *params).rows.first.first }

  it 'leaves values as strings by default, like pg' do
    PostgreSQL.connect(**server_options) { expect(it.query('select 1, true').rows).to eq([%w[1 t]]) }
  end

  it 'decodes built-in types when asked to' do
    sql = "select 1::int2, 2::int4, 3::int8, 4::oid, true, 1.5::float4, 2.5::float8, 1.10::numeric, 'x'::text"
    expect(connect { it.query(sql).rows.first }).to eq([1, 2, 3, 4, true, 1.5, 2.5, BigDecimal('1.10'), 'x'])
  end

  it 'decodes dates, timestamps and bytea' do
    sql = "select date '2026-12-16', timestamptz '2026-12-16 09:41:07.5+00', '\\x00ff'::bytea"
    expect(connect { it.query(sql).rows.first })
      .to eq([Date.new(2026, 12, 16), Time.utc(2026, 12, 16, 9, 41, 7.5), "\x00\xFF".b])
  end

  it 'decodes json and jsonb' do
    expect(value(%(select '{"a": [1, null]}'::jsonb))).to eq({ 'a' => [1, nil] })
  end

  it 'decodes NULL as nil' do
    expect(value('select null::int4')).to be_nil
  end

  it 'decodes arrays' do
    expect(connect { it.query("select '{1,2,NULL}'::int4[], '{a,\"b c\"}'::text[], '{{t,f}}'::bool[]").rows.first })
      .to eq([[1, 2, nil], ['a', 'b c'], [[true, false]]])
  end

  it 'decodes results with parameters, and in pipelines' do
    connect do |connection|
      results = connection.pipeline { it.query('select $1::int4 + 1', 41) }
      expect([connection.query('select $1::int8', 7).rows, results.first.rows]).to eq([[[7]], [[42]]])
    end
  end

  it 'decodes prepared statements' do
    connect { expect(it.prepare('select $1::int4 * 2').query(21).rows).to eq([[42]]) }
  end

  it 'decodes rows as they are fetched' do
    rows = connect { it.each_row('select i from generate_series(1, 3) as i', batch_size: 2).to_a }
    expect(rows).to eq([{ 'i' => 1 }, { 'i' => 2 }, { 'i' => 3 }])
  end

  describe 'types defined in the database' do
    # Yields a connection in a transaction that's made a domain and an enum,
    # which go when the connection closes.
    def with_defined_types
      connect do |connection|
        connection.query('begin')
        connection.query("create domain positive as int4 check (value > 0); create type mood as enum ('ok', 'meh')")
        yield connection
      end
    end

    it 'decodes a domain as its base type, and arrays of it' do
      rows = with_defined_types { it.query("select 5::positive, '{1,2}'::positive[]").rows }
      expect(rows).to eq([[5, [1, 2]]])
    end

    it 'leaves enums as strings, and decodes arrays of them' do
      rows = with_defined_types { it.query("select 'ok'::mood, '{ok,meh}'::mood[]").rows }
      expect(rows).to eq([['ok', %w[ok meh]]])
    end

    it 'decodes them in rows as they are fetched' do
      rows = with_defined_types { it.each_row("select 3::positive as number, '{ok}'::mood[] as moods").to_a }
      expect(rows).to eq([{ 'number' => 3, 'moods' => ['ok'] }])
    end
  end
end
