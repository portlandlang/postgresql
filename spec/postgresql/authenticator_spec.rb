# frozen_string_literal: true

RSpec.describe PostgreSQL::Authenticator do
  def settings(**) = PostgreSQL::ConnectionSettings.new(environment: { 'USER' => 'alice' }, host: '/tmp', **)

  let(:cleartext_request) { PostgreSQL::Protocol::Backend::AuthenticationCleartextPassword.new }

  it 'answers a cleartext password request with the password' do
    authenticator = described_class.new(settings(password: 'swordfish'))

    expect(authenticator.response_to(cleartext_request))
      .to eq(PostgreSQL::Protocol::Frontend::PasswordMessage.new(password: 'swordfish'))
  end

  describe 'MD5' do
    def recorded_request
      File.open(session_path('md5_password', :backend), 'rb') do |io|
        PostgreSQL::Protocol::Reader.new(io, decoder: PostgreSQL::Protocol::Decoder.new).read_message
      end
    end

    it "answers with the same hashed password as psql's" do
      authenticator = described_class.new(settings(user: 'md5_user', password: 'swordfish'))
      startup_message_length = session_bytes('md5_password', :frontend).unpack1('N')
      psql_answer = session_bytes('md5_password', :frontend).byteslice(startup_message_length, 41)

      expect(authenticator.response_to(recorded_request).encode).to eq(psql_answer)
    end

    it 'raises a ConnectionError without a password' do
      expect { described_class.new(settings).response_to(recorded_request) }
        .to raise_error(PostgreSQL::ConnectionError, /no password supplied/)
    end
  end

  describe 'SCRAM-SHA-256' do
    subject(:authenticator) { described_class.new(settings(password: 'pencil')) }

    def sasl(*mechanisms) = PostgreSQL::Protocol::Backend::AuthenticationSASL.new(mechanisms:)

    it 'starts SCRAM-SHA-256 when the server offers it' do
      expect(authenticator.response_to(sasl('SCRAM-SHA-256-PLUS', 'SCRAM-SHA-256'))).to have_attributes(
        class: PostgreSQL::Protocol::Frontend::SASLInitialResponse,
        mechanism: 'SCRAM-SHA-256',
        data: start_with('n,,n=,r=')
      )
    end

    it 'raises a ConnectionError when the server offers no mechanism it supports' do
      expect { authenticator.response_to(sasl('SCRAM-SHA-256-PLUS')) }
        .to raise_error(PostgreSQL::ConnectionError, /none of the server's SASL authentication mechanisms/)
    end

    it 'raises a ConnectionError without a password' do
      expect { described_class.new(settings).response_to(sasl('SCRAM-SHA-256')) }
        .to raise_error(PostgreSQL::ConnectionError, /no password supplied/)
    end

    it 'raises a ProtocolError for a SASL step before SASL has started' do
      step = PostgreSQL::Protocol::Backend::AuthenticationSASLContinue.new(data: 'r=x')

      expect { authenticator.response_to(step) }.to raise_error(PostgreSQL::ProtocolError, /SASL/)
    end

    it 'raises a ConnectionError when the server accepts before proving it knows the password' do
      authenticator.response_to(sasl('SCRAM-SHA-256'))

      expect { authenticator.response_to(PostgreSQL::Protocol::Backend::AuthenticationOk.new) }
        .to raise_error(PostgreSQL::ConnectionError, /server accepted the connection before SCRAM finished/)
    end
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
