# frozen_string_literal: true

RSpec.describe PostgreSQL::Connection, :server do
  describe '#protocol_version' do
    it 'is 3.0 by default, like libpq' do
      PostgreSQL.connect(**server_options) { expect(it.protocol_version).to eq('3.0') }
    end

    it 'is 3.2 when asked for' do
      PostgreSQL.connect(**server_options(max_protocol_version: '3.2')) { expect(it.protocol_version).to eq('3.2') }
    end

    it 'is the latest when asked for' do
      PostgreSQL.connect(**server_options(max_protocol_version: 'latest')) do |connection|
        expect(connection.protocol_version).to eq('3.2')
      end
    end

    it 'runs queries with 3.2' do
      PostgreSQL.connect(**server_options(max_protocol_version: '3.2')) do |connection|
        expect(connection.query('select 1 as one').rows).to eq([['1']])
      end
    end
  end

  describe 'a server that only knows 3.0' do
    let(:server) { DowngradingServer.new }

    let(:options) { { host: '127.0.0.1', port: server.port, user: 'postgres', sslmode: 'disable', connect_timeout: 2 } }

    after { server.stop }

    it 'carries on with 3.0 when the minimum allows it' do
      PostgreSQL.connect(**options, max_protocol_version: '3.2') { expect(it.protocol_version).to eq('3.0') }
    end

    it 'fails when the minimum is newer' do
      expect { described_class.new(**options, min_protocol_version: '3.2') }
        .to raise_error(PostgreSQL::ConnectionError,
                        'server only supports protocol version 3.0, but min_protocol_version was set to 3.2')
    end
  end
end
