# frozen_string_literal: true

RSpec.describe PostgreSQL::ConnectionSettings do
  let(:environment) { { 'USER' => 'alice' } }

  def servers(**) = described_class.new(environment:, **).servers.map { [it.host, it.port] }

  it 'takes several hosts and ports, as comma-separated lists' do
    expect(servers(host: 'one.example.com,two.example.com', port: '5432,5433'))
      .to eq([['one.example.com', 5432], ['two.example.com', 5433]])
  end

  it 'keeps several ports as a list' do
    expect(described_class.new(environment:, host: 'one,two', port: '5432,5433').port).to eq('5432,5433')
  end

  it 'keeps one port as a number' do
    expect(described_class.new(environment:, host: 'one', port: '5433').port).to eq(5433)
  end

  it 'reads several hosts from a URL' do
    url = 'postgresql://alice@one.example.com:5432,two.example.com:5433/shop?sslmode=disable'

    expect(servers(url:)).to eq([['one.example.com', 5432], ['two.example.com', 5433]])
  end

  it 'reads the rest of a URL with several hosts' do
    url = 'postgresql://carol:secret@one.example.com,two.example.com/shop?application_name=billing'

    expect(described_class.new(environment:, url:))
      .to have_attributes(user: 'carol', password: 'secret', database: 'shop', application_name: 'billing')
  end

  it 'gives hosts without a port in a URL 5432' do
    expect(servers(url: 'postgresql://one.example.com:6543,two.example.com/shop'))
      .to eq([['one.example.com', 6543], ['two.example.com', 5432]])
  end

  it 'reads IPv6 addresses among several hosts in a URL' do
    expect(servers(url: 'postgresql://[::1]:6543,127.0.0.1/shop')).to eq([['::1', 6543], ['127.0.0.1', 5432]])
  end

  it 'reads PGHOST and PGPORT lists' do
    variables = { 'PGHOST' => 'one,two', 'PGPORT' => '1,2' }

    expect(described_class.new(environment: environment.merge(variables)).servers.map(&:port)).to eq([1, 2])
  end

  it 'makes settings for one server' do
    settings = described_class.new(environment:, host: 'one,two', port: '5432,5433', password: 'secret')
    single = settings.for_server(settings.servers.last)

    expect(single).to have_attributes(host: 'two', port: 5433, password: 'secret', user: 'alice')
  end
end
