# frozen_string_literal: true

RSpec.describe PostgreSQL::Protocol::Frontend::Describe do
  it 'encodes the same bytes psql sends to describe the unnamed portal' do
    message = described_class.new(target: :portal)

    expect(session_bytes('bind', :frontend)).to include(message.encode)
  end

  it 'encodes a named statement' do
    expect(described_class.new(target: :statement, name: 'greet').encode).to eq("D\0\0\0\x0BSgreet\0".b)
  end
end
