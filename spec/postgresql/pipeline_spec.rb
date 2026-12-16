# frozen_string_literal: true

RSpec.describe PostgreSQL::Pipeline, :server do
  let(:connection) { PostgreSQL::Connection.new(**server_options) }

  before { connection.query('create temporary table things (id integer primary key)') }

  after { connection.close }

  def ids = connection.query('select id from things order by id').rows.flatten

  def pipeline_until_error(&)
    connection.pipeline(&)
  rescue PostgreSQL::ServerError
    nil
  end

  it 'returns a Result for each query, in order' do
    results = connection.pipeline do |pipeline|
      pipeline.query('select 1 as one')
      pipeline.query('select 2 as two')
    end

    expect(results.map(&:to_a)).to eq([[{ 'one' => '1' }], [{ 'two' => '2' }]])
  end

  it 'binds parameters' do
    results = connection.pipeline { it.query('select $1::integer * 2 as double', 21) }

    expect(results.first.rows).to eq([['42']])
  end

  it 'runs commands' do
    connection.pipeline do |pipeline|
      pipeline.query('insert into things values ($1)', 1)
      pipeline.query('insert into things values ($1)', 2)
    end

    expect(ids).to eq(%w[1 2])
  end

  it 'returns no Results for no queries' do
    expect(connection.pipeline { nil }).to eq([])
  end

  it 'raises the first error' do
    expect { connection.pipeline { it.query('select 1 / 0') } }.to raise_error(PostgreSQL::DivisionByZero)
  end

  it 'skips the queries after an error' do
    pipeline_until_error do |pipeline|
      pipeline.query('select 1 / 0')
      pipeline.query('insert into things values (1)')
    end

    expect(ids).to eq([])
  end

  it 'rolls back the queries before an error, as one transaction' do
    pipeline_until_error do |pipeline|
      pipeline.query('insert into things values (1)')
      pipeline.query('insert into things values (1)')
    end

    expect(ids).to eq([])
  end

  it 'is usable after an error' do
    pipeline_until_error { it.query('select 1 / 0') }

    expect(connection.query('select 1 as one').rows).to eq([['1']])
  end

  it 'leaves a transaction block failed after an error' do
    connection.query('begin')
    pipeline_until_error { it.query('select 1 / 0') }

    expect(connection.transaction_status).to eq(:failed)
  end

  it 'runs prepared statements' do
    statement = connection.prepare('select $1::integer + 1 as next')
    results = connection.pipeline { |pipeline| [1, 2].each { pipeline.query(statement, it) } }

    expect(results.map(&:rows)).to eq([[['2']], [['3']]])
  end
end
