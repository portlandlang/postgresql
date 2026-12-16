# frozen_string_literal: true

RSpec.describe PostgreSQL::PreparedStatement, :server do
  subject(:statement) { connection.prepare('select $1::integer + $2::integer as sum') }

  let(:connection) { PostgreSQL::Connection.new(**server_options) }

  after { connection.close }

  it 'runs with parameters' do
    expect(statement.query(40, 2).to_a).to eq([{ 'sum' => '42' }])
  end

  it 'runs again with other parameters' do
    statement.query(40, 2)

    expect(statement.query(1, 1).rows).to eq([['2']])
  end

  it 'has the type OIDs of its parameters' do
    expect(statement.parameter_types).to eq([23, 23])
  end

  it 'has its columns' do
    expect(statement.columns).to eq(['sum'])
  end

  it 'has no columns when it returns no rows' do
    connection.query('create temporary table things (id integer)')

    expect(connection.prepare('insert into things values ($1)').columns).to eq([])
  end

  it 'is named on the server' do
    statement

    expect(connection.query('select name from pg_prepared_statements').rows).to eq([[statement.name]])
  end

  it 'has a name of its own' do
    expect(connection.prepare('select 1').name).not_to eq(statement.name)
  end

  it 'is closed on the server' do
    statement.close

    expect(connection.query('select name from pg_prepared_statements').rows).to eq([])
  end

  it "can't run once closed" do
    statement.close

    expect { statement.query(1, 2) }.to raise_error(PostgreSQL::InvalidSqlStatementName)
  end

  it 'raises ServerError when sql is wrong' do
    expect { connection.prepare('select from where') }.to raise_error(PostgreSQL::SyntaxError)
  end

  it 'leaves the connection usable after an error' do
    prepare_wrong_sql

    expect(connection.query('select 1 as one').rows).to eq([['1']])
  end

  it 'raises ServerError when running fails' do
    divide = connection.prepare('select 1 / $1::integer')

    expect { divide.query(0) }.to raise_error(PostgreSQL::DivisionByZero)
  end

  it 'raises ConnectionError once the connection is closed' do
    statement
    connection.close

    expect { statement.query(1, 2) }.to raise_error(PostgreSQL::ConnectionError, 'connection is closed')
  end

  def prepare_wrong_sql
    connection.prepare('select from where')
  rescue PostgreSQL::SyntaxError
    nil
  end
end
