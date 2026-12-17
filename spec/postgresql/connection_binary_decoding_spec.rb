# frozen_string_literal: true

RSpec.describe PostgreSQL::Connection, :server do
  def connect(&) = PostgreSQL.connect(**server_options(decode_types: true), &)

  # The rows of sql, in text and in binary, decoded.
  def both_formats(sql)
    connect { |connection| %i[text binary].map { connection.query(sql, result_format: it).rows } }
  end

  def binary(sql) = connect { it.query(sql, result_format: :binary).rows.first }

  it 'decodes binary results as it decodes text ones' do
    text, binary = both_formats(<<~SQL)
      select true, false, 1::int2, -2::int4, 9223372036854775807::int8, 4294967295::oid,
             1.5::float4, -2.25::float8, 'NaN'::float8, 'Infinity'::float8,
             '\\x00ff'::bytea, date '2026-12-16', timestamp '2026-12-16 09:41:07.123456',
             '{"a": [1, null]}'::json, '{"a": [1, null]}'::jsonb, null::int4
    SQL
    expect(binary.first[0..7] + binary.first[10..]).to eq(text.first[0..7] + text.first[10..])
  end

  it 'decodes binary NaN and infinity floats' do
    nan, infinity = binary("select 'NaN'::float8, '-Infinity'::float4")
    expect([nan.nan?, infinity]).to eq([true, -Float::INFINITY])
  end

  it 'decodes binary numerics, keeping every digit' do
    values = binary(<<~SQL)
      select 0::numeric, 1.10::numeric, -12345678901234567890.000123456789::numeric, 0.0001::numeric,
             10000::numeric, 'NaN'::numeric, 'Infinity'::numeric, '-Infinity'::numeric
    SQL
    expect(values.map { it.to_s('F') })
      .to eq(['0.0', '1.1', '-12345678901234567890.000123456789', '0.0001', '10000.0', 'NaN', 'Infinity', '-Infinity'])
  end

  it 'decodes binary timestamptz as the same moment, in local time, as pg does' do
    time = binary("select timestamptz '2026-12-16 09:41:07.5+05:30'").first
    expect([time, time.utc_offset]).to eq([Time.utc(2026, 12, 16, 4, 11, 7.5), Time.now.utc_offset])
  end

  it 'decodes binary infinite dates and timestamps as strings, as in text' do
    expect(binary("select 'infinity'::date, '-infinity'::timestamp, 'infinity'::timestamptz"))
      .to eq(%w[infinity -infinity infinity])
  end

  it 'decodes binary text in the client encoding' do
    values = binary("select 'größe ✓'::text, 'x'::varchar, 'y'::char(2), 'z'::name")
    expect([values, values.map(&:encoding).uniq]).to eq([['größe ✓', 'x', 'y ', 'z'], [Encoding::UTF_8]])
  end

  it 'decodes binary uuids as their usual text' do
    expect(binary("select 'a0eebc99-9c0b-4ef8-bb6d-6bb9bd380a11'::uuid"))
      .to eq(['a0eebc99-9c0b-4ef8-bb6d-6bb9bd380a11'])
  end

  it 'decodes binary arrays, nested, with NULLs' do
    expect(binary("select '{{1,NULL},{3,4}}'::int4[], '{a,\"b c\"}'::text[], '{}'::int4[], '[0:1]={7,8}'::int8[]"))
      .to eq([[[1, nil], [3, 4]], ['a', 'b c'], [], [7, 8]])
  end

  it 'decodes binary enums, domains and arrays of them' do
    values = connect do |connection|
      connection.query("begin; create domain label as text; create type mood as enum ('ok', 'meh')")
      connection.query("select 'x'::label, 'ok'::mood, '{ok,meh}'::mood[]", result_format: :binary).rows.first
    end
    expect(values).to eq(['x', 'ok', %w[ok meh]])
  end

  it 'leaves binary values of other types as bytes' do
    expect(binary("select interval '1 day'").first.encoding).to eq(Encoding::BINARY)
  end
end
