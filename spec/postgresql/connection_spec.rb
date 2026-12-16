# frozen_string_literal: true

require 'socket'

RSpec.describe PostgreSQL::Connection, :server do
  describe 'once connected' do
    subject(:connection) { described_class.new(**server_options) }

    after { connection.close }

    it 'is ready for a query, outside a transaction' do
      expect(connection.transaction_status).to eq(:idle)
    end

    it 'knows the server parameters' do
      expect(connection.parameters).to include('server_encoding' => 'UTF8', 'client_encoding' => 'UTF8')
    end

    it 'knows its server process' do
      expect(connection.process_id).to be_a(Integer).and be_positive
    end

    it 'is open' do
      expect(connection).not_to be_closed
    end
  end

  it 'connects with a URL' do
    connection = described_class.new(server_url)

    expect(connection.transaction_status).to eq(:idle)
  ensure
    connection&.close
  end

  it 'sends the application name' do
    connection = described_class.new(**server_options(application_name: 'connection spec'))

    expect(connection.parameters['application_name']).to eq('connection spec')
  ensure
    connection&.close
  end

  describe '#close' do
    it 'closes the connection' do
      connection = described_class.new(**server_options)
      connection.close

      expect(connection).to be_closed
    end

    it 'can be called again' do
      connection = described_class.new(**server_options)
      connection.close

      expect { connection.close }.not_to raise_error
    end
  end

  it 'raises a ServerError when the server refuses the connection' do
    expect { described_class.new(**server_options(database: 'missing')) }.to raise_error(
      an_instance_of(PostgreSQL::ServerError)
        .and(having_attributes(code: '3D000', message: 'database "missing" does not exist'))
    )
  end

  it 'raises a ConnectionError when nothing is listening' do
    listener = TCPServer.new('127.0.0.1', 0)
    port = listener.addr[1]
    listener.close

    expect { described_class.new(**server_options(port:)) }
      .to raise_error(PostgreSQL::ConnectionError, /127\.0\.0\.1:#{port}/)
  end
end
