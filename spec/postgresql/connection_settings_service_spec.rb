# frozen_string_literal: true

RSpec.describe PostgreSQL::ConnectionSettings do
  let(:services) { File.expand_path('../fixtures/services', __dir__) }
  let(:environment) { { 'USER' => 'bob', 'HOME' => File.join(services, 'no-home') } }

  def settings(**) = described_class.new(environment:, servicefile: File.join(services, 'pg_service.conf'), **)

  it "takes the service's settings" do
    expect(settings(service: 'shop'))
      .to have_attributes(host: 'db.example.com', port: 5433, database: 'shop', user: 'alice', sslmode: 'require')
  end

  it 'reads the service URL parameter' do
    url = 'postgresql:///?service=shop'

    expect(settings(url:).host).to eq('db.example.com')
  end

  it 'reads PGSERVICE and PGSERVICEFILE' do
    variables = { 'PGSERVICE' => 'shop', 'PGSERVICEFILE' => File.join(services, 'pg_service.conf') }

    expect(described_class.new(environment: environment.merge(variables)).host).to eq('db.example.com')
  end

  it 'lets options win over the service' do
    expect(settings(service: 'shop', port: 6543).port).to eq(6543)
  end

  it 'lets the URL win over the service' do
    expect(settings(service: 'shop', url: 'postgresql://elsewhere.example.com').host).to eq('elsewhere.example.com')
  end

  it 'wins over environment variables, as in libpq' do
    environment['PGHOST'] = 'environment.example.com'

    expect(settings(service: 'shop').host).to eq('db.example.com')
  end

  it "falls back to the system's service file, in PGSYSCONFDIR" do
    environment['PGSYSCONFDIR'] = File.join(services, 'system')

    expect(settings(service: 'reports').database).to eq('reports')
  end

  it "looks in the user's service file first" do
    environment['PGSYSCONFDIR'] = File.join(services, 'system')

    expect(settings(service: 'warehouse').host).to eq('user-warehouse.example.com')
  end

  it 'looks in ~/.pg_service.conf by default' do
    environment['HOME'] = File.join(services, 'home')

    expect(described_class.new(environment:, service: 'home').host).to eq('home.example.com')
  end

  it "rejects a service that isn't defined, in libpq's words" do
    expect { settings(service: 'nowhere') }
      .to raise_error(ArgumentError, 'definition of service "nowhere" not found')
  end

  it 'rejects a line without =' do
    expect { settings(service: 'broken', servicefile: File.join(services, 'syntax_error.conf')) }
      .to raise_error(ArgumentError, /syntax error in service file ".*syntax_error.conf", line 3/)
  end

  it 'rejects settings it does not support' do
    expect { settings(service: 'pooled', servicefile: File.join(services, 'unsupported.conf')) }
      .to raise_error(ArgumentError, /unsupported setting "target_session_attrs" in service file/)
  end
end
