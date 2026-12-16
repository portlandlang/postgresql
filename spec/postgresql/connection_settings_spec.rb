# frozen_string_literal: true

RSpec.describe PostgreSQL::ConnectionSettings do
  describe 'defaults' do
    subject(:settings) { described_class.new }

    it 'connects to localhost on 5432' do
      expect(settings).to have_attributes(host: 'localhost', port: 5432)
    end

    it 'connects as the operating system user, to the database of the same name' do
      expect(settings).to have_attributes(user: ENV.fetch('USER'), database: ENV.fetch('USER'))
    end

    it 'sends no application name' do
      expect(settings.application_name).to be_nil
    end
  end

  it 'takes keyword options' do
    settings = described_class.new(host: 'db.example.com', port: 6543, user: 'alice', database: 'shop')

    expect(settings).to have_attributes(host: 'db.example.com', port: 6543, user: 'alice', database: 'shop')
  end

  it 'rejects options it does not know' do
    expect { described_class.new(colour: 'blue') }.to raise_error(ArgumentError, /colour/)
  end

  it 'defaults the database to the user' do
    expect(described_class.new(user: 'alice').database).to eq('alice')
  end

  describe 'from a URL' do
    it 'reads host, port, user, database and query parameters' do
      settings = described_class.new(url: 'postgresql://alice@db.example.com:6543/shop?application_name=billing')

      expect(settings).to have_attributes(
        host: 'db.example.com', port: 6543, user: 'alice', database: 'shop', application_name: 'billing'
      )
    end

    it 'accepts the postgres:// scheme too' do
      expect(described_class.new(url: 'postgres://alice@db.example.com/shop').host).to eq('db.example.com')
    end

    it 'percent-decodes the user and database' do
      settings = described_class.new(url: 'postgresql://al%40ice@db.example.com/my%20shop')

      expect(settings).to have_attributes(user: 'al@ice', database: 'my shop')
    end

    it 'strips the brackets from an IPv6 host' do
      expect(described_class.new(url: 'postgresql://[::1]:6543/shop').host).to eq('::1')
    end

    it 'lets keyword options win over the URL' do
      settings = described_class.new(url: 'postgresql://alice@db.example.com/shop', database: 'other')

      expect(settings.database).to eq('other')
    end

    it 'rejects query parameters it does not support, like libpq' do
      expect { described_class.new(url: 'postgresql://db.example.com/shop?colour=blue') }
        .to raise_error(ArgumentError, /colour/)
    end

    it 'rejects other schemes' do
      expect { described_class.new(url: 'mysql://db.example.com/shop') }
        .to raise_error(ArgumentError, /postgresql:/)
    end
  end

  describe '#startup_parameters' do
    it 'lists the parameters that have values' do
      settings = described_class.new(user: 'alice', database: 'shop')

      expect(settings.startup_parameters).to eq(user: 'alice', database: 'shop')
    end

    it 'includes the application name when there is one' do
      settings = described_class.new(user: 'alice', application_name: 'billing')

      expect(settings.startup_parameters).to eq(user: 'alice', database: 'alice', application_name: 'billing')
    end
  end
end
