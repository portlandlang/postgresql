# frozen_string_literal: true

RSpec.describe PostgreSQL::Connection, :server do
  describe '#each_row' do
    subject(:connection) { described_class.new(**server_options) }

    after { connection.close }

    let(:numbers) { 'select n from generate_series(1, 5) as n' }

    it 'yields each row as a Hash' do
      rows = []
      connection.each_row(numbers, batch_size: 2) { rows << it }

      expect(rows).to eq([1, 2, 3, 4, 5].map { { 'n' => it.to_s } })
    end

    it 'returns an Enumerator without a block' do
      expect(connection.each_row(numbers).map { it['n'] }).to eq(%w[1 2 3 4 5])
    end

    it 'binds parameters' do
      rows = connection.each_row('select n from generate_series(1, $1::integer) as n', 3, batch_size: 2).to_a

      expect(rows.size).to eq(3)
    end

    it 'raises ServerError for an error' do
      expect { connection.each_row('select 1 / 0 as value').to_a }.to raise_error(PostgreSQL::DivisionByZero)
    end

    it 'fetches a batch at a time, yielding the rows before a later row fails' do
      rows = []
      failing = 'select 1 / (3 - n) as value from generate_series(1, 5) as n'
      each_row_until_error(failing, batch_size: 1) { rows << it }

      expect(rows).to eq([{ 'value' => '0' }, { 'value' => '1' }])
    end

    it 'is usable after an error' do
      each_row_until_error('select 1 / 0 as value', batch_size: 1) { nil }

      expect(connection.query('select 1 as one').rows).to eq([['1']])
    end

    it 'is usable after leaving early' do
      connection.each_row(numbers, batch_size: 2).first

      expect(connection.query('select 1 as one').rows).to eq([['1']])
    end

    it 'is idle after leaving early' do
      connection.each_row(numbers, batch_size: 2).first

      expect(connection.transaction_status).to eq(:idle)
    end

    it 'stays in a transaction' do
      connection.query('begin')
      connection.each_row(numbers, batch_size: 2).to_a

      expect(connection.transaction_status).to eq(:in_transaction)
    end

    it 'returns text in the client encoding' do
      connection.query("set client_encoding to 'LATIN1'")
      row = connection.each_row("select 'café' as word").first

      expect(row['word']).to eq('café'.encode(Encoding::ISO_8859_1))
    end

    it 'yields nothing for a command' do
      connection.query('create temporary table things (id integer)')

      expect(connection.each_row('insert into things values (1)').to_a).to eq([])
    end

    it 'yields nothing for an empty query' do
      expect(connection.each_row('').to_a).to eq([])
    end

    it 'raises ArgumentError for a batch size below 1' do
      expect { connection.each_row(numbers, batch_size: 0).to_a }.to raise_error(ArgumentError)
    end

    it 'runs prepared statements too' do
      statement = connection.prepare('select n from generate_series(1, $1::integer) as n')

      expect(statement.each_row(3, batch_size: 2).map { it['n'] }).to eq(%w[1 2 3])
    end

    def each_row_until_error(sql, batch_size:, &)
      connection.each_row(sql, batch_size:, &)
    rescue PostgreSQL::ServerError
      nil
    end
  end
end
