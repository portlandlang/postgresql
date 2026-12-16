# frozen_string_literal: true

RSpec.describe PostgreSQL::Authenticator do
  def settings(**) = PostgreSQL::ConnectionSettings.new(environment: { 'USER' => 'alice' }, host: '/tmp', **)

  let(:cleartext_request) { PostgreSQL::Protocol::Backend::AuthenticationCleartextPassword.new }

  it 'answers a cleartext password request with the password' do
    authenticator = described_class.new(settings(password: 'swordfish'))

    expect(authenticator.response_to(cleartext_request))
      .to eq(PostgreSQL::Protocol::Frontend::PasswordMessage.new(password: 'swordfish'))
  end

  it 'has nothing to send once the server accepts' do
    expect(described_class.new(settings).response_to(PostgreSQL::Protocol::Backend::AuthenticationOk.new)).to be_nil
  end

  it 'raises a ConnectionError when the server wants a password and there is none' do
    authenticator = described_class.new(settings)

    expect { authenticator.response_to(cleartext_request) }
      .to raise_error(PostgreSQL::ConnectionError, %r{socket "/tmp/\.s\.PGSQL\.5432" failed: no password supplied})
  end
end
