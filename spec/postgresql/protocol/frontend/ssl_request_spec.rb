# frozen_string_literal: true

RSpec.describe PostgreSQL::Protocol::Frontend::SSLRequest do
  it 'encodes the same bytes psql sends first when it wants TLS' do
    expect(session_bytes('ssl_request', :frontend)).to start_with(described_class.new.encode)
  end

  it 'is 8 bytes: its length, then the SSL request code' do
    expect(described_class.new.encode).to eq([8, 80_877_103].pack('l>l>'))
  end
end
