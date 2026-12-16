# frozen_string_literal: true

RSpec.describe PostgreSQL::Protocol::Frontend::Close do
  it 'encodes the same bytes psql sends to close a named statement' do
    message = described_class.new(target: :statement, name: 'greet')

    expect(session_bytes('prepared', :frontend)).to include(message.encode)
  end

  it 'encodes the unnamed portal' do
    expect(described_class.new(target: :portal).encode).to eq("C\0\0\0\x06P\0".b)
  end
end
