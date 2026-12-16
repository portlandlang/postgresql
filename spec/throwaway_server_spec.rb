# frozen_string_literal: true

require 'open3'
require 'socket'

RSpec.describe ThrowawayServer do
  subject(:server) { described_class.new }

  after { server.stop }

  it 'accepts TCP connections once started' do
    server.start

    expect { TCPSocket.new(server.host, server.port).close }.not_to raise_error
  end

  it 'refuses TCP connections once stopped' do
    server.start
    server.stop

    expect { TCPSocket.new(server.host, server.port) }.to raise_error(Errno::ECONNREFUSED)
  end

  describe 'password_user' do
    def psql_as_password_user(password)
      environment = { 'PGPASSWORD' => password }
      connection = "host=#{server.host} port=#{server.port} user=#{server.password_user} dbname=#{server.database}"
      system(environment, 'psql', '--no-psqlrc', connection, '--command', 'select 1', out: File::NULL, err: File::NULL)
    end

    before { server.start }

    it 'logs in with the password' do
      expect(psql_as_password_user(server.password)).to be(true)
    end

    it 'cannot log in with another password' do
      expect(psql_as_password_user('wrong')).to be(false)
    end
  end

  it 'has a scram_user that logs in with SCRAM-SHA-256' do
    server.start
    connection = "host=#{server.host} port=#{server.port} user=#{server.scram_user} dbname=#{server.database} " \
                 'require_auth=scram-sha-256'
    command = ['psql', '--no-psqlrc', connection, '--command', 'select 1']

    expect(system({ 'PGPASSWORD' => server.password }, *command, out: File::NULL, err: File::NULL)).to be(true)
  end

  it 'has an md5_user that logs in with MD5' do
    server.start
    connection = "host=#{server.host} port=#{server.port} user=#{server.md5_user} dbname=#{server.database} " \
                 'require_auth=md5'
    command = ['psql', '--no-psqlrc', connection, '--command', 'select 1']

    expect(system({ 'PGPASSWORD' => server.password }, *command, out: File::NULL, err: File::NULL)).to be(true)
  end

  it 'serves TLS with a certificate its certificate authority signed' do
    server.start
    connection = "host=#{server.host} port=#{server.port} user=#{server.user} dbname=#{server.database} " \
                 "sslmode=verify-full sslrootcert=#{server.certificates.authority_path}"
    sql = 'select ssl from pg_stat_ssl where pid = pg_backend_pid()'

    expect(Open3.capture2('psql', '--no-psqlrc', '--tuples-only', connection, '--command', sql))
      .to match([" t\n\n", be_success])
  end

  it 'has a cert_user that logs in with a client certificate' do
    server.start
    connection = "host=#{server.host} port=#{server.port} user=#{server.cert_user} dbname=#{server.database} " \
                 "sslmode=require sslcert=#{server.certificates.client_certificate_path} " \
                 "sslkey=#{server.certificates.client_key_path}"

    expect(system('psql', '--no-psqlrc', connection, '--command', 'select 1', out: File::NULL, err: File::NULL))
      .to be(true)
  end

  describe 'tls_user and plaintext_user' do
    def psql(user:, sslmode:)
      connection = "host=#{server.host} port=#{server.port} user=#{user} dbname=#{server.database} sslmode=#{sslmode}"
      system('psql', '--no-psqlrc', connection, '--command', 'select 1', out: File::NULL, err: File::NULL)
    end

    before { server.start }

    it 'lets tls_user log in over TLS only' do
      expect([psql(user: server.tls_user, sslmode: 'require'), psql(user: server.tls_user, sslmode: 'disable')])
        .to eq([true, false])
    end

    it 'lets plaintext_user log in without TLS only' do
      expect([psql(user: server.plaintext_user, sslmode: 'require'),
              psql(user: server.plaintext_user, sslmode: 'disable')])
        .to eq([false, true])
    end
  end

  it 'removes its directory once stopped' do
    server.start
    directory = server.directory
    server.stop

    expect(File.exist?(directory)).to be(false)
  end
end
