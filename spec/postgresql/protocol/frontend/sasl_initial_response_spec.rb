# frozen_string_literal: true

RSpec.describe PostgreSQL::Protocol::Frontend::SASLInitialResponse do
  it 'encodes the same bytes psql sends to start SCRAM-SHA-256' do
    frontend = session_bytes('scram_sha_256', :frontend)
    # The client nonce is 18 random bytes, so 24 base64 characters.
    client_first_message = frontend[%r{n,,n=,r=[A-Za-z0-9+/]{24}}]
    message = described_class.new(mechanism: 'SCRAM-SHA-256', data: client_first_message)

    expect(frontend).to include(message.encode)
  end
end
