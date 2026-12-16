# frozen_string_literal: true

RSpec.describe PostgreSQL::Connection, :server do
  describe '#query with parameters' do
    subject(:connection) { described_class.new(**server_options) }

    after { connection.close }

    def divide_by_zero
      connection.query('select 1 / $1::integer', 0)
    rescue PostgreSQL::DivisionByZero
      nil
    end

    it 'binds the parameters to $1, $2, …' do
      result = connection.query('select $1::integer + $2::integer as sum', 40, 2)

      expect(result.to_a).to eq([{ 'sum' => '42' }])
    end

    it 'sends nil as NULL' do
      expect(connection.query('select $1::text is null as missing', nil).rows).to eq([['t']])
    end

    it 'sends values as text, never into the SQL' do
      sneaky = "'); drop table things; --"

      expect(connection.query('select $1::text as value', sneaky).rows).to eq([[sneaky]])
    end

    it 'sends other values as their to_s' do
      expect(connection.query('select $1::numeric * 2 as double, $2::boolean as yes', 1.5, true).rows)
        .to eq([%w[3.0 t]])
    end

    it 'converts strings to the client encoding' do
      connection.query("set client_encoding to 'LATIN1'")

      expect(connection.query('select length($1::text) as length', 'café').rows).to eq([['4']])
    end

    it 'returns the command tag of a command' do
      connection.query('create temporary table things (id integer)')

      expect(connection.query('insert into things values ($1), ($2)', 1, 2).affected_rows).to eq(2)
    end

    it 'raises ServerError for an error' do
      expect { connection.query('select 1 / $1::integer', 0) }.to raise_error(PostgreSQL::DivisionByZero)
    end

    it 'is still usable after an error' do
      divide_by_zero

      expect(connection.query('select $1::integer as one', 1).rows).to eq([['1']])
    end

    it 'tracks the transaction status' do
      connection.query('begin')
      connection.query('select $1::integer', 1)

      expect(connection.transaction_status).to eq(:in_transaction)
    end
  end
end
