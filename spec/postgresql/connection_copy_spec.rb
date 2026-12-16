# frozen_string_literal: true

RSpec.describe PostgreSQL::Connection, :server do
  subject(:connection) { described_class.new(**server_options) }

  before { connection.query('create temporary table things (id integer, name text)') }

  after { connection.close }

  def things = connection.query('select id, name from things order by id').rows

  def until_error
    yield
  rescue StandardError
    nil
  end

  describe '#copy_out' do
    let(:copy_things) { 'copy things to stdout' }

    before { connection.query("insert into things values (1, 'one'), (2, null)") }

    it 'yields each row, as COPY TO STDOUT writes it' do
      rows = []
      connection.copy_out(copy_things) { rows << it }

      expect(rows).to eq(["1\tone\n", "2\t\\N\n"])
    end

    it 'returns an Enumerator without a block' do
      expect(connection.copy_out(copy_things).to_a).to eq(["1\tone\n", "2\t\\N\n"])
    end

    it 'returns the Result, with the number of rows copied' do
      expect(connection.copy_out(copy_things) { nil }.affected_rows).to eq(2)
    end

    it 'yields text in the client encoding' do
      connection.query("set client_encoding to 'LATIN1'")
      rows = connection.copy_out("copy (select 'café') to stdout").to_a

      expect(rows).to eq(["café\n".encode(Encoding::ISO_8859_1)])
    end

    it 'yields binary data for the binary format' do
      data = connection.copy_out("#{copy_things} with (format binary)").to_a.join

      expect([data.encoding, data.byteslice(0, 6)]).to eq([Encoding::BINARY, 'PGCOPY'.b])
    end

    it 'raises ServerError for an error' do
      expect { connection.copy_out('copy nothing to stdout') { nil } }.to raise_error(PostgreSQL::UndefinedTable)
    end

    it 'raises what the block raises' do
      expect { connection.copy_out(copy_things) { raise 'stop' } }.to raise_error(RuntimeError, 'stop')
    end

    it 'leaves the connection usable after leaving early' do
      connection.copy_out(copy_things).first

      expect(connection.query('select 1 as one').rows).to eq([['1']])
    end
  end

  describe '#copy_in' do
    let(:copy_things) { 'copy things from stdin' }

    it 'copies what the block writes' do
      connection.copy_in(copy_things) { it << "1\tone\n" << "2\t\\N\n" }

      expect(things).to eq([%w[1 one], ['2', nil]])
    end

    it 'returns the Result, with the number of rows copied' do
      expect(connection.copy_in(copy_things) { it << "1\tone\n" }.affected_rows).to eq(1)
    end

    it "doesn't need writes to line up with rows" do
      connection.copy_in(copy_things) { it << "1\to" << "ne\n2\t" << "two\n" }

      expect(things).to eq([%w[1 one], %w[2 two]])
    end

    it 'copies more than a buffer full' do
      rows = Array.new(20_000) { "#{it}\tthing number #{it}\n" }
      connection.copy_in(copy_things) { |copy| rows.each { copy << it } }

      expect(connection.query('select count(*) from things').rows).to eq([['20000']])
    end

    it 'converts text to the client encoding' do
      connection.query("set client_encoding to 'LATIN1'")
      connection.copy_in(copy_things) { it << "1\tcafé\n" }
      connection.query("set client_encoding to 'UTF8'")

      expect(things).to eq([%w[1 café]])
    end

    it 'raises ServerError for bad data' do
      expect { connection.copy_in(copy_things) { it << "one\n" } }.to raise_error(PostgreSQL::InvalidTextRepresentation)
    end

    it 'raises what the block raises' do
      expect { connection.copy_in(copy_things) { raise 'stop' } }.to raise_error(RuntimeError, 'stop')
    end

    it 'copies nothing when the block raises' do
      until_error { connection.copy_in(copy_things) { (it << "1\tone\n") && raise('stop') } }

      expect(things).to eq([])
    end

    it 'leaves the connection usable when the block raises' do
      until_error { connection.copy_in(copy_things) { raise 'stop' } }

      expect(connection.query('select 1 as one').rows).to eq([['1']])
    end

    it 'copies nothing when the block leaves early' do
      [1].each { |id| connection.copy_in(copy_things) { break id } }

      expect(things).to eq([])
    end
  end

  describe '#query with COPY' do
    it 'refuses COPY FROM STDIN, which needs #copy_in' do
      expect { connection.query('copy things from stdin') }
        .to raise_error(PostgreSQL::QueryCanceled, /needs Connection#copy_in/)
    end

    it 'is usable after refusing it' do
      until_error { connection.query('copy things from stdin') }

      expect(connection.query('select 1 as one').rows).to eq([['1']])
    end

    it 'drops the rows of COPY TO STDOUT, which needs #copy_out' do
      connection.query("insert into things values (1, 'one')")

      expect(connection.query('copy things to stdout')).to have_attributes(rows: [], affected_rows: 1)
    end
  end
end
