# frozen_string_literal: true

RSpec.describe PostgreSQL::ServerList do
  def servers(host:, port:) = described_class.new(host:, port:).servers.map { [it.host, it.port] }

  it 'has one server for one host and port' do
    expect(servers(host: 'db.example.com', port: 6543)).to eq([['db.example.com', 6543]])
  end

  it 'has a server for each host, in order' do
    expect(servers(host: 'one.example.com,two.example.com', port: '5432,5433'))
      .to eq([['one.example.com', 5432], ['two.example.com', 5433]])
  end

  it 'uses one port for every host' do
    expect(servers(host: 'one.example.com,two.example.com', port: 6543))
      .to eq([['one.example.com', 6543], ['two.example.com', 6543]])
  end

  it 'uses 5432 for an empty port, like libpq' do
    expect(servers(host: 'one.example.com,two.example.com', port: '6543,'))
      .to eq([['one.example.com', 6543], ['two.example.com', 5432]])
  end

  it 'uses the default socket directory for an empty host, like libpq' do
    expect(servers(host: ',db.example.com', port: '1,5432')).to eq([['/tmp', 1], ['db.example.com', 5432]])
  end

  it "rejects ports that don't match the hosts, in libpq's words" do
    expect { servers(host: 'a,b,c', port: '1,2') }
      .to raise_error(ArgumentError, 'could not match 2 port numbers to 3 hosts')
  end

  it 'rejects a port that is not a number' do
    expect { servers(host: 'a', port: 'x') }.to raise_error(ArgumentError, 'invalid port number: "x"')
  end
end
