# frozen_string_literal: true

RSpec.describe PostgreSQL::ConnectionSettings do
  describe 'defaults' do
    subject(:settings) { described_class.new(environment:) }

    let(:environment) { { 'USER' => 'alice' } }

    it 'connects over a Unix socket, on port 5432' do
      expect(settings).to have_attributes(unix_socket?: true, port: 5432)
    end

    it 'looks for the socket in /tmp when no usual directory has one for the port' do
      expect(described_class.new(environment:, port: 1).host).to eq('/tmp')
    end

    it 'connects as the operating system user, to the database of the same name' do
      expect(settings).to have_attributes(user: 'alice', database: 'alice')
    end

    it 'sends no application name' do
      expect(settings.application_name).to be_nil
    end

    it 'needs a user when USER is not set' do
      expect { described_class.new(environment: {}) }.to raise_error(ArgumentError, /USER/)
    end

    it 'reads the process environment unless told otherwise' do
      expect(described_class.new(user: 'alice').port).to eq(Integer(ENV.fetch('PGPORT', 5432)))
    end
  end

  describe 'environment variables' do
    let(:environment) do
      {
        'PGAPPNAME' => 'billing',
        'PGDATABASE' => 'shop',
        'PGHOST' => 'db.example.com',
        'PGPORT' => '6543',
        'PGUSER' => 'bob',
        'USER' => 'alice'
      }
    end

    it 'reads defaults from them, like libpq' do
      expect(described_class.new(environment:)).to have_attributes(
        application_name: 'billing',
        database: 'shop',
        host: 'db.example.com',
        port: 6543,
        user: 'bob'
      )
    end

    it 'lets the URL win over them' do
      settings = described_class.new(environment:, url: 'postgresql://carol@other.example.com/books')

      expect(settings).to have_attributes(database: 'books', host: 'other.example.com', port: 6543, user: 'carol')
    end

    it 'lets keyword options win over them' do
      expect(described_class.new(environment:, host: 'other.example.com').host).to eq('other.example.com')
    end

    it 'ignores empty ones' do
      settings = described_class.new(environment: { 'PGHOST' => '', 'PGPORT' => '', 'USER' => 'alice' })

      expect(settings).to have_attributes(unix_socket?: true, port: 5432)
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

    it 'describes its address as the socket path' do
      expect(described_class.new(host: '/tmp', port: 6543).address).to eq('socket "/tmp/.s.PGSQL.6543"')
    end

    it 'describes a TCP address as host:port' do
      expect(described_class.new(host: 'db.example.com', port: 6543).address).to eq('db.example.com:6543')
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

  describe 'password' do
    let(:environment) { { 'USER' => 'alice' } }

    it 'has none by default' do
      expect(described_class.new(environment:).password).to be_nil
    end

    it 'takes a keyword option' do
      expect(described_class.new(environment:, password: 'swordfish').password).to eq('swordfish')
    end

    it 'reads a percent-encoded password from the URL' do
      settings = described_class.new(environment:, url: 'postgresql://alice:sword%40fish@db.example.com/shop')

      expect(settings.password).to eq('sword@fish')
    end

    it 'reads the password URL parameter' do
      settings = described_class.new(environment:, url: 'postgresql://alice@db.example.com/shop?password=swordfish')

      expect(settings.password).to eq('swordfish')
    end

    it 'reads PGPASSWORD' do
      settings = described_class.new(environment: environment.merge('PGPASSWORD' => 'swordfish'))

      expect(settings.password).to eq('swordfish')
    end

    it 'keeps it out of #inspect' do
      expect(described_class.new(environment:, password: 'swordfish').inspect).not_to include('swordfish')
    end

    it 'shows that there is one in #inspect' do
      expect(described_class.new(environment:, password: 'swordfish').inspect).to include('password=[FILTERED]')
    end

    it 'shows a missing one in #inspect' do
      expect(described_class.new(environment:).inspect).to include('password=nil')
    end

    it 'keeps it out of the startup parameters' do
      settings = described_class.new(environment:, password: 'swordfish')

      expect(settings.startup_parameters).not_to have_key(:password)
    end
  end

  describe 'connect timeout' do
    let(:environment) { { 'USER' => 'alice' } }

    it 'waits indefinitely by default' do
      expect(described_class.new(environment:).connect_timeout).to be_nil
    end

    it 'takes seconds as a keyword option' do
      expect(described_class.new(environment:, connect_timeout: 10).connect_timeout).to eq(10)
    end

    it 'reads the connect_timeout URL parameter' do
      settings = described_class.new(environment:, url: 'postgresql://db.example.com/shop?connect_timeout=10')

      expect(settings.connect_timeout).to eq(10)
    end

    it 'reads PGCONNECT_TIMEOUT' do
      settings = described_class.new(environment: environment.merge('PGCONNECT_TIMEOUT' => '10'))

      expect(settings.connect_timeout).to eq(10)
    end

    it 'waits indefinitely for zero or less, like libpq' do
      expect(described_class.new(environment:, connect_timeout: 0).connect_timeout).to be_nil
    end

    it 'rejects a timeout that is not a whole number' do
      expect { described_class.new(environment:, connect_timeout: 'soon') }.to raise_error(ArgumentError)
    end
  end

  describe 'sslmode' do
    let(:environment) { { 'USER' => 'alice' } }

    it 'prefers TLS by default, like libpq' do
      expect(described_class.new(environment:).sslmode).to eq('prefer')
    end

    it 'takes a keyword option' do
      expect(described_class.new(environment:, sslmode: 'verify-full').sslmode).to eq('verify-full')
    end

    it 'reads the sslmode URL parameter' do
      settings = described_class.new(environment:, url: 'postgresql://db.example.com/shop?sslmode=require')

      expect(settings.sslmode).to eq('require')
    end

    it 'reads PGSSLMODE' do
      expect(described_class.new(environment: environment.merge('PGSSLMODE' => 'disable')).sslmode).to eq('disable')
    end

    it "rejects a mode libpq doesn't have, in libpq's words" do
      expect { described_class.new(environment:, sslmode: 'always') }
        .to raise_error(ArgumentError, 'invalid sslmode value: "always"')
    end
  end

  describe 'sslrootcert' do
    let(:environment) { { 'HOME' => '/home/alice', 'USER' => 'alice' } }

    it "is ~/.postgresql/root.crt by default, like libpq's" do
      expect(described_class.new(environment:).sslrootcert).to eq('/home/alice/.postgresql/root.crt')
    end

    it 'takes a keyword option' do
      expect(described_class.new(environment:, sslrootcert: '/etc/ca.crt').sslrootcert).to eq('/etc/ca.crt')
    end

    it 'reads the sslrootcert URL parameter' do
      settings = described_class.new(environment:, url: 'postgresql://db.example.com/shop?sslrootcert=/etc/ca.crt')

      expect(settings.sslrootcert).to eq('/etc/ca.crt')
    end

    it 'reads PGSSLROOTCERT' do
      settings = described_class.new(environment: environment.merge('PGSSLROOTCERT' => '/etc/ca.crt'))

      expect(settings.sslrootcert).to eq('/etc/ca.crt')
    end

    it 'makes verify-full the default sslmode when it is "system", like libpq' do
      expect(described_class.new(environment:, sslrootcert: 'system').sslmode).to eq('verify-full')
    end

    it 'rejects a weaker sslmode with "system", in libpq\'s words' do
      expect { described_class.new(environment:, sslrootcert: 'system', sslmode: 'require') }
        .to raise_error(ArgumentError, 'weak sslmode "require" may not be used with sslrootcert=system ' \
                                       '(use "verify-full")')
    end
  end

  describe 'sslcert and sslkey' do
    let(:environment) { { 'HOME' => '/home/alice', 'USER' => 'alice' } }

    it "are ~/.postgresql/postgresql.crt and .key by default, like libpq's" do
      expect(described_class.new(environment:)).to have_attributes(
        sslcert: '/home/alice/.postgresql/postgresql.crt',
        sslkey: '/home/alice/.postgresql/postgresql.key'
      )
    end

    it 'take keyword options' do
      expect(described_class.new(environment:, sslcert: '/etc/client.crt', sslkey: '/etc/client.key'))
        .to have_attributes(sslcert: '/etc/client.crt', sslkey: '/etc/client.key')
    end

    it 'read the sslcert and sslkey URL parameters' do
      url = 'postgresql://db.example.com/shop?sslcert=/etc/client.crt&sslkey=/etc/client.key'

      expect(described_class.new(environment:, url:))
        .to have_attributes(sslcert: '/etc/client.crt', sslkey: '/etc/client.key')
    end

    it 'read PGSSLCERT and PGSSLKEY' do
      variables = { 'PGSSLCERT' => '/etc/client.crt', 'PGSSLKEY' => '/etc/client.key' }

      expect(described_class.new(environment: environment.merge(variables)))
        .to have_attributes(sslcert: '/etc/client.crt', sslkey: '/etc/client.key')
    end
  end

  describe 'sslsni' do
    let(:environment) { { 'USER' => 'alice' } }

    it 'is on ("1") by default, like libpq' do
      expect(described_class.new(environment:).sslsni).to eq('1')
    end

    it 'takes "0", or false, to turn it off' do
      expect([described_class.new(environment:, sslsni: '0'), described_class.new(environment:, sslsni: false)])
        .to all(have_attributes(sslsni: '0'))
    end

    it 'reads the sslsni URL parameter' do
      expect(described_class.new(environment:, url: 'postgresql://db.example.com/shop?sslsni=0').sslsni).to eq('0')
    end

    it 'reads PGSSLSNI' do
      expect(described_class.new(environment: environment.merge('PGSSLSNI' => '0')).sslsni).to eq('0')
    end

    it 'rejects other values' do
      expect { described_class.new(environment:, sslsni: 'maybe') }
        .to raise_error(ArgumentError, 'invalid sslsni value: "maybe"')
    end
  end

  describe 'sslnegotiation' do
    let(:environment) { { 'USER' => 'alice' } }

    it 'asks with an SSLRequest ("postgres") by default, like libpq' do
      expect(described_class.new(environment:).sslnegotiation).to eq('postgres')
    end

    it 'takes "direct" as a keyword option' do
      settings = described_class.new(environment:, sslnegotiation: 'direct', sslmode: 'require')

      expect(settings.sslnegotiation).to eq('direct')
    end

    it 'reads the sslnegotiation URL parameter' do
      url = 'postgresql://db.example.com/shop?sslnegotiation=direct&sslmode=require'

      expect(described_class.new(environment:, url:).sslnegotiation).to eq('direct')
    end

    it 'reads PGSSLNEGOTIATION' do
      variables = { 'PGSSLNEGOTIATION' => 'direct', 'PGSSLMODE' => 'require' }

      expect(described_class.new(environment: environment.merge(variables)).sslnegotiation).to eq('direct')
    end

    it 'rejects other values' do
      expect { described_class.new(environment:, sslnegotiation: 'sideways') }
        .to raise_error(ArgumentError, 'invalid sslnegotiation value: "sideways"')
    end

    it "rejects direct with an sslmode that could fall back to no TLS, in libpq's words" do
      expect { described_class.new(environment:, sslnegotiation: 'direct') }
        .to raise_error(ArgumentError, 'weak sslmode "prefer" may not be used with sslnegotiation=direct ' \
                                       '(use "require", "verify-ca", or "verify-full")')
    end
  end

  describe 'channel_binding' do
    let(:environment) { { 'USER' => 'alice' } }

    it 'is prefer by default, like libpq' do
      expect(described_class.new(environment:).channel_binding).to eq('prefer')
    end

    it 'takes a keyword option' do
      expect(described_class.new(environment:, channel_binding: 'require').channel_binding).to eq('require')
    end

    it 'reads the channel_binding URL parameter' do
      url = 'postgresql://db.example.com/shop?channel_binding=disable'

      expect(described_class.new(environment:, url:).channel_binding).to eq('disable')
    end

    it 'reads PGCHANNELBINDING' do
      settings = described_class.new(environment: environment.merge('PGCHANNELBINDING' => 'require'))

      expect(settings.channel_binding).to eq('require')
    end

    it "rejects other values, in libpq's words" do
      expect { described_class.new(environment:, channel_binding: 'always') }
        .to raise_error(ArgumentError, 'invalid channel_binding value: "always"')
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
