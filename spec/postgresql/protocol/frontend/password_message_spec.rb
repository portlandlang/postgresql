# frozen_string_literal: true

RSpec.describe PostgreSQL::Protocol::Frontend::PasswordMessage do
  it 'encodes the same bytes psql sends for a cleartext password' do
    message = described_class.new(password: 'swordfish')

    expect(session_bytes('cleartext_password', :frontend)).to include(message.encode)
  end
end
