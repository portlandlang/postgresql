# frozen_string_literal: true

RSpec.describe PostgreSQL::Protocol::Frontend::Bind do
  it 'encodes the same bytes psql sends to bind the unnamed statement' do
    message = described_class.new(values: ['41'], result_formats: [:text])

    expect(session_bytes('bind', :frontend)).to include(message.encode)
  end

  it 'encodes the same bytes psql sends to bind a named statement' do
    message = described_class.new(statement: 'greet', values: ['hello'], result_formats: [:text])

    expect(session_bytes('prepared', :frontend)).to include(message.encode)
  end

  it 'encodes nil as NULL, a length of -1' do
    message = described_class.new(values: [nil])

    expect(message.encode).to eq("B\0\0\0\x10\0\0\0\0\0\x01\xFF\xFF\xFF\xFF\0\0".b)
  end

  it 'encodes values by their bytes, whatever their encoding' do
    message = described_class.new(values: ['é'])

    expect(message.encode).to end_with("\0\x01\0\0\0\x02\xC3\xA9\0\0".b)
  end
end
