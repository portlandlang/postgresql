# frozen_string_literal: true

RSpec.describe PostgreSQL::ConnectionSettings do
  let(:environment) { { 'USER' => 'alice' } }

  def versions(**) = described_class.new(environment:, **).then { [it.min_protocol_version, it.max_protocol_version] }

  it 'asks for protocol 3.0 by default, like libpq' do
    expect(versions).to eq(%w[3.0 3.0])
  end

  it 'takes max_protocol_version' do
    expect(versions(max_protocol_version: '3.2')).to eq(%w[3.0 3.2])
  end

  it 'takes latest' do
    expect(versions(max_protocol_version: 'latest')).to eq(%w[3.0 latest])
  end

  it 'asks for the latest when min_protocol_version is above 3.0, like libpq' do
    expect(versions(min_protocol_version: '3.2')).to eq(%w[3.2 latest])
  end

  it 'reads the URL parameters' do
    url = 'postgresql://db.example.com/shop?min_protocol_version=3.0&max_protocol_version=3.2'

    expect(described_class.new(environment:, url:).max_protocol_version).to eq('3.2')
  end

  it 'reads PGMINPROTOCOLVERSION and PGMAXPROTOCOLVERSION' do
    variables = { 'PGMINPROTOCOLVERSION' => '3.2', 'PGMAXPROTOCOLVERSION' => '3.2' }

    expect(described_class.new(environment: environment.merge(variables)).min_protocol_version).to eq('3.2')
  end

  it 'rejects other versions' do
    expect { versions(max_protocol_version: '3.1') }
      .to raise_error(ArgumentError, 'invalid max_protocol_version value: "3.1"')
  end

  it 'rejects a minimum above the maximum' do
    expect { versions(min_protocol_version: '3.2', max_protocol_version: '3.0') }
      .to raise_error(ArgumentError, 'min_protocol_version "3.2" is greater than max_protocol_version "3.0"')
  end

  it 'turns the maximum into the version to ask for' do
    expect(described_class.new(environment:, max_protocol_version: 'latest').protocol_version)
      .to eq(PostgreSQL::Protocol::VERSION_3_2)
  end
end
