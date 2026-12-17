# frozen_string_literal: true

RSpec.describe PostgreSQL::Connection, :server do
  let(:forty_two) { "\x00\x00\x00\x2A".b }

  def connect(&) = PostgreSQL.connect(**server_options, &)

  it 'asks for text results by default' do
    connect { expect(it.query('select $1::int4', 42).rows).to eq([['42']]) }
  end

  it 'asks for binary results when told to, leaving them as bytes, like pg' do
    rows = connect { it.query('select $1::int4, $2::text', 42, 'hi', result_format: :binary).rows }
    expect([rows, rows.first.map(&:encoding)]).to eq([[[forty_two, 'hi'.b]], [Encoding::BINARY, Encoding::BINARY]])
  end

  it 'asks for binary results without parameters, as one statement' do
    connect { expect(it.query('select 42::int4', result_format: :binary).rows).to eq([[forty_two]]) }
  end

  it 'asks for binary results for rows as they are fetched' do
    rows = connect { it.each_row('select 42::int4 as answer', result_format: :binary).to_a }
    expect(rows).to eq([{ 'answer' => forty_two }])
  end

  it 'asks for binary results from prepared statements' do
    connect do |connection|
      statement = connection.prepare('select $1::int4 as answer')
      expect([statement.query(42, result_format: :binary).rows, statement.each_row(42, result_format: :binary).to_a])
        .to eq([[[forty_two]], [{ 'answer' => forty_two }]])
    end
  end

  it 'asks for binary results in pipelines' do
    results = connect { |connection| connection.pipeline { it.query('select $1::int4', 42, result_format: :binary) } }
    expect(results.first.rows).to eq([[forty_two]])
  end

  it 'rejects other formats' do
    connect do |connection|
      expect { connection.query('select 1', result_format: :json) }
        .to raise_error(ArgumentError, 'format must be :text or :binary, not :json')
    end
  end
end
