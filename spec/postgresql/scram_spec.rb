# frozen_string_literal: true

require 'yaml'

RSpec.describe PostgreSQL::SCRAM do
  let(:rfc) { YAML.safe_load_file(File.expand_path('../fixtures/scram/rfc7677.yml', __dir__)) }
  let(:scram) { described_class.new(password: rfc['password'], nonce: rfc['client_nonce'], user: rfc['user']) }

  # The server-first-message, with one attribute replaced.
  def server_first_message(**attributes)
    rfc['server_first_message'].split(',').map do |attribute|
      name = attribute[0].to_sym
      attributes.key?(name) ? "#{name}=#{attributes[name]}" : attribute
    end.join(',')
  end

  describe 'the RFC 7677 exchange' do
    it 'starts with the client-first-message' do
      expect(scram.client_first_message).to eq(rfc['client_first_message'])
    end

    it 'answers the server-first-message with a proof' do
      expect(scram.client_final_message(rfc['server_first_message'])).to eq(rfc['client_final_message'])
    end

    it "accepts the server's signature" do
      scram.client_final_message(rfc['server_first_message'])

      expect { scram.verify(rfc['server_final_message']) }.not_to raise_error
    end
  end

  describe "psql's recorded exchange" do
    let(:frontend) { session_bytes('scram_sha_256', :frontend) }

    # The server-first-message and server-final-message.
    let(:server_messages) do
      File.open(session_path('scram_sha_256', :backend), 'rb') do |io|
        reader = PostgreSQL::Protocol::Reader.new(io)
        Array.new(3) { reader.read_message }.drop(1).map(&:data)
      end
    end

    let(:scram) do
      nonce = frontend[%r{n,,n=,r=([A-Za-z0-9+/]{24})}, 1]
      described_class.new(password: 'swordfish', nonce:)
    end

    it 'sends the same client-final-message as psql' do
      client_final_message = frontend[%r{c=biws,r=[A-Za-z0-9+/]{48},p=[A-Za-z0-9+/]{43}=}]

      expect(scram.client_final_message(server_messages.first)).to eq(client_final_message)
    end

    it "accepts the server's signature" do
      scram.client_final_message(server_messages.first)

      expect { scram.verify(server_messages.last) }.not_to raise_error
    end
  end

  describe 'as PostgreSQL uses it' do
    let(:scram) { described_class.new(password: 'pencil') }

    it 'sends no user name, since the server uses the startup user' do
      expect(scram.client_first_message).to start_with('n,,n=,r=')
    end

    it 'makes a fresh nonce from 18 random bytes, like libpq' do
      nonce = scram.client_first_message.delete_prefix('n,,n=,r=')

      expect(nonce.unpack1('m0').bytesize).to eq(18)
    end

    it 'prepares the password with SASLprep' do
      roman_nine = described_class.new(password: "\u{2168}", nonce: 'abc')
      ix = described_class.new(password: 'IX', nonce: 'abc')

      expect(roman_nine.client_final_message('r=abcdef,s=c2FsdA==,i=1'))
        .to eq(ix.client_final_message('r=abcdef,s=c2FsdA==,i=1'))
    end
  end

  describe 'channel binding' do
    def final_message(**) = described_class.new(password: 'pencil', nonce: 'abc', **).client_final_message(server_first)

    let(:server_first) { 'r=abcdef,s=c2FsdA==,i=1' }

    it 'starts with the GS2 header it is given' do
      scram = described_class.new(password: 'pencil', nonce: 'abc', gs2_header: 'p=tls-server-end-point,,')

      expect(scram.client_first_message).to eq('p=tls-server-end-point,,n=,r=abc')
    end

    it 'sends the GS2 header and the channel binding data, in base64, in c=' do
      header_and_data = ['p=tls-server-end-point,,'.b + "\x01\x02".b].pack('m0')

      expect(final_message(gs2_header: 'p=tls-server-end-point,,', channel_binding_data: "\x01\x02".b))
        .to start_with("c=#{header_and_data},r=abcdef,")
    end

    it 'sends "y,," when the client could bind, but the server offered no way to' do
      expect(final_message(gs2_header: 'y,,')).to start_with('c=eSws,r=abcdef,')
    end

    it 'proves the password over the channel binding too' do
      expect(final_message(gs2_header: 'y,,').split(',p=').last)
        .not_to eq(final_message.split(',p=').last)
    end
  end

  describe 'checking the server' do
    it 'rejects a nonce that does not start with ours' do
      expect { scram.client_final_message(server_first_message(r: 'someone-elses-nonce')) }
        .to raise_error(PostgreSQL::ConnectionError, /nonce mismatch/)
    end

    it 'rejects a nonce that is only ours' do
      expect { scram.client_final_message(server_first_message(r: rfc['client_nonce'])) }
        .to raise_error(PostgreSQL::ConnectionError, /nonce mismatch/)
    end

    it 'rejects an iteration count below 1' do
      expect { scram.client_final_message(server_first_message(i: '0')) }
        .to raise_error(PostgreSQL::ProtocolError, /invalid iteration count/)
    end

    it 'rejects a salt that is not base64' do
      expect { scram.client_final_message(server_first_message(s: 'not base64!')) }
        .to raise_error(PostgreSQL::ProtocolError, /invalid salt/)
    end

    it 'rejects a message with attributes missing' do
      expect { scram.client_final_message('r=rOprNGfwEbeRWgbNEkqO%hvYDpWUa2RaTCAfuxFIlj)hNlF$k0') }
        .to raise_error(PostgreSQL::ProtocolError, /attribute "s" expected/)
    end

    it 'rejects the wrong server signature' do
      scram.client_final_message(rfc['server_first_message'])

      expect { scram.verify("v=#{['x' * 32].pack('m0')}") }
        .to raise_error(PostgreSQL::ConnectionError, /incorrect server signature/)
    end

    it 'raises the error the server reports instead of a signature' do
      scram.client_final_message(rfc['server_first_message'])

      expect { scram.verify('e=invalid-proof') }
        .to raise_error(PostgreSQL::ConnectionError, /error received from server in SCRAM exchange: invalid-proof/)
    end

    it 'cannot verify before it has sent its proof' do
      expect { scram.verify(rfc['server_final_message']) }.to raise_error(PostgreSQL::ProtocolError, /state/)
    end
  end
end
