# frozen_string_literal: true

RSpec.describe PostgreSQL::Connection, :server do
  subject(:connection) { described_class.new(**server_options) }

  after { connection.close }

  let(:awkward) { %(it's a \\ backslash, "quoted", café) }

  it 'quotes identifiers the server reads back as they were' do
    table = connection.quote_identifier('Awkward "Table"')
    connection.query("create temporary table #{table} (id integer)")

    expect(connection.query("select relname from pg_class where relname = 'Awkward \"Table\"'").rows.size).to eq(1)
  end

  it 'quotes literals the server reads back as they were' do
    expect(connection.query("select #{connection.quote_literal(awkward)} as value").rows).to eq([[awkward]])
  end

  it 'escapes strings the server reads back as they were' do
    expect(connection.query("select '#{connection.escape_string(awkward)}' as value").rows).to eq([[awkward]])
  end

  it 'escapes strings for standard_conforming_strings off too' do
    connection.query('set standard_conforming_strings = off')
    connection.query('set escape_string_warning = off')

    expect(connection.query("select '#{connection.escape_string(awkward)}' as value").rows).to eq([[awkward]])
  end

  it 'quotes literals in the client encoding' do
    connection.query("set client_encoding to 'LATIN1'")

    expect(connection.quote_literal('café').encoding).to eq(Encoding::ISO_8859_1)
  end
end
