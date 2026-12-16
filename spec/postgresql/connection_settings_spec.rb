# frozen_string_literal: true

RSpec.describe PostgreSQL::ConnectionSettings do
  describe 'defaults' do
    subject(:settings) { described_class.new }

    it 'connects over a Unix socket, on port 5432' do
      expect(settings).to have_attributes(unix_socket?: true, port: 5432)
    end

    it 'looks for the socket in /tmp when no usual directory has one for the port' do
      expect(described_class.new(port: 1).host).to eq('/tmp')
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

  describe 'Unix sockets' do
    it 'treats a host that is a directory path as a socket directory' do
      settings = described_class.new(host: '/var/run/postgresql', port: 6543)

      expect(settings).to have_attributes(unix_socket?: true, socket_path: '/var/run/postgresql/.s.PGSQL.6543')
    end

    it 'treats any other host as a TCP host' do
      expect(described_class.new(host: 'db.example.com')).to have_attributes(unix_socket?: false, socket_path: nil)
    end

    it 'reads a percent-encoded socket directory from a URL' do
      expect(described_class.new(url: 'postgresql://%2Fvar%2Frun%2Fpostgresql/shop').host).to eq('/var/run/postgresql')
    end

    it 'reads a socket directory from the host URL parameter' do
      expect(described_class.new(url: 'postgresql:///shop?host=/var/run/postgresql').host).to eq('/var/run/postgresql')
    end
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
