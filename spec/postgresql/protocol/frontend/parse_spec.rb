# frozen_string_literal: true

RSpec.describe PostgreSQL::Protocol::Frontend::Parse do
  it 'encodes the same bytes psql sends for the unnamed statement' do
    message = described_class.new(sql: 'select $1::integer + 1 as next ')

    expect(session_bytes('bind', :frontend)).to include(message.encode)
  end

  it 'encodes the same bytes psql sends for a named statement' do
    message = described_class.new(name: 'greet', sql: 'select $1::text as greeting ')

    expect(session_bytes('prepared', :frontend)).to include(message.encode)
  end

  it 'encodes parameter type OIDs' do
    message = described_class.new(sql: 'select $1', parameter_types: [23])

    expect(message.encode).to eq("P\0\0\0\x15\0select $1\0\0\x01\0\0\0\x17".b)
  end
end
