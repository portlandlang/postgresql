# frozen_string_literal: true

RSpec.describe PostgreSQL::Protocol::Frontend::SASLResponse do
  it 'encodes the same bytes psql sends to finish SCRAM-SHA-256' do
    frontend = session_bytes('scram_sha_256', :frontend)
    # Both nonces are 24 base64 characters, and the proof is 32 bytes, so 43
    # characters and padding.
    client_final_message = frontend[%r{c=biws,r=[A-Za-z0-9+/]{48},p=[A-Za-z0-9+/]{43}=}]
    message = described_class.new(data: client_final_message)

    expect(frontend).to include(message.encode)
  end
end
