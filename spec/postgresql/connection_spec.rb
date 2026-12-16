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

  it "raises the SQLSTATE's ServerError when the server refuses the connection" do
    expect { described_class.new(**server_options(database: 'missing')) }.to raise_error(
      an_instance_of(PostgreSQL::UndefinedDatabase)
        .and(having_attributes(code: '3D000', message: 'database "missing" does not exist'))
    )
  end

  describe '#query' do
    subject(:connection) { described_class.new(**server_options) }

    after { connection.close }

    it 'returns rows of strings, with NULL as nil' do
      result = connection.query("select 1 as number, 'one' as name union all select 2, null")

      expect(result.to_a).to eq([{ 'number' => '1', 'name' => 'one' }, { 'number' => '2', 'name' => nil }])
    end

    it 'returns the command tag of a statement without rows' do
      result = connection.query('create temporary table things (id integer)')

      expect(result).to have_attributes(command_tag: 'CREATE TABLE', rows: [])
    end

    it 'counts affected rows' do
      connection.query('create temporary table things (id integer)')

      expect(connection.query('insert into things values (1), (2), (3)').affected_rows).to eq(3)
    end

    it 'returns the last result of several statements' do
      expect(connection.query('select 1 as first; select 2 as second').to_a).to eq([{ 'second' => '2' }])
    end

    it 'returns an empty result for an empty query' do
      expect(connection.query(';')).to have_attributes(columns: [], rows: [], command_tag: nil)
    end

    it 'tracks the transaction status' do
      connection.query('begin')

      expect(connection.transaction_status).to eq(:in_transaction)
    end

    it 'keeps server parameters up to date' do
      connection.query("set application_name = 'renamed'")

      expect(connection.parameters['application_name']).to eq('renamed')
    end

    it "raises the SQLSTATE's ServerError for an error" do
      expect { connection.query('select 1 / 0') }
        .to raise_error(an_instance_of(PostgreSQL::DivisionByZero).and(having_attributes(code: '22012')))
    end

    def divide_by_zero
      connection.query('select 1 / 0')
    rescue PostgreSQL::ServerError
      # expected
    end

    it 'stays usable after an error' do
      divide_by_zero

      expect(connection.query('select 1 as one').rows).to eq([['1']])
    end

    it 'marks a transaction failed after an error inside it' do
      connection.query('begin')
      divide_by_zero

      expect(connection.transaction_status).to eq(:failed)
    end

    it 'raises a ConnectionError once closed' do
      connection.close

      expect { connection.query('select 1') }.to raise_error(PostgreSQL::ConnectionError, /closed/)
    end
  end

  describe 'text encoding' do
    subject(:connection) { described_class.new(**server_options) }

    after { connection.close }

    def value(sql) = connection.query(sql).rows.first.first

    it "follows the server's client_encoding" do
      expect(connection.encoding).to eq(Encoding::UTF_8)
    end

    it 'returns values in the client encoding' do
      expect(value("select 'héllo' as greeting")).to eq('héllo')
    end

    it 'names columns in the client encoding' do
      expect(connection.query('select 1 as "ñ"').columns).to eq(['ñ'])
    end

    it 'raises errors with messages in the client encoding' do
      expect { connection.query("do $$ begin raise exception 'ünïcode'; end $$") }
        .to raise_error(PostgreSQL::ServerError, 'ünïcode')
    end

    it 'converts queries to the client encoding, and values from it, after it changes' do
      connection.query("set client_encoding = 'LATIN1'")

      expect(value("select 'é' as letter")).to eq('é'.encode(Encoding::ISO_8859_1))
    end

    it 'returns binary strings for SQL_ASCII' do
      connection.query("set client_encoding = 'SQL_ASCII'")

      expect(value("select 'x' as letter").encoding).to eq(Encoding::BINARY)
    end
  end

  describe 'notices' do
    subject(:connection) { described_class.new(**server_options) }

    after { connection.close }

    let(:raise_notice) { "do $$ begin raise notice 'hello' using hint = 'wave back'; end $$" }

    it 'prints them to stderr by default, like libpq' do
      expect { connection.query(raise_notice) }.to output("NOTICE:  hello\n").to_stderr
    end

    it 'passes them to the block given to #on_notice instead' do
      notices = []
      connection.on_notice { notices << it }
      connection.query(raise_notice)

      expect(notices).to match([have_attributes(severity: 'NOTICE', message: 'hello', hint: 'wave back')])
    end

    it 'leave the query result alone' do
      connection.on_notice { nil }

      expect(connection.query(raise_notice).command_tag).to eq('DO')
    end
  end

  describe 'cleartext password authentication' do
    def password_options(**) = server_options(user: server.password_user, **)

    it 'logs in with the password' do
      connection = described_class.new(**password_options(password: server.password))

      expect(connection.query('select current_user').rows).to eq([[server.password_user]])
    ensure
      connection&.close
    end

    it 'logs in with the password over a Unix socket' do
      connection = described_class.new(**password_options(host: server.socket_directory, password: server.password))

      expect(connection.transaction_status).to eq(:idle)
    ensure
      connection&.close
    end

    it 'raises InvalidPassword for the wrong password' do
      expect { described_class.new(**password_options(password: 'wrong')) }
        .to raise_error(PostgreSQL::InvalidPassword, /password authentication failed/)
    end

    it 'raises a ConnectionError without a password' do
      expect { described_class.new(**password_options, environment: { 'USER' => 'alice' }) }
        .to raise_error(PostgreSQL::ConnectionError, /no password supplied/)
    end
  end

  describe 'SCRAM-SHA-256 authentication' do
    def scram_options(**) = server_options(user: server.scram_user, **)

    it 'logs in with the password' do
      connection = described_class.new(**scram_options(password: server.password))

      expect(connection.query('select current_user').rows).to eq([[server.scram_user]])
    ensure
      connection&.close
    end

    it 'logs in with the password over a Unix socket' do
      connection = described_class.new(**scram_options(host: server.socket_directory, password: server.password))

      expect(connection.transaction_status).to eq(:idle)
    ensure
      connection&.close
    end

    it 'raises InvalidPassword for the wrong password' do
      expect { described_class.new(**scram_options(password: 'wrong')) }
        .to raise_error(PostgreSQL::InvalidPassword, /password authentication failed/)
    end

    it 'binds SCRAM to the TLS connection (SCRAM-SHA-256-PLUS) when channel_binding is require' do
      connection = described_class.new(**scram_options(password: server.password, sslmode: 'require',
                                                       channel_binding: 'require'))

      expect(connection.query('select current_user').rows).to eq([[server.scram_user]])
    ensure
      connection&.close
    end

    it 'logs in without channel binding over TLS when channel_binding is disable' do
      connection = described_class.new(**scram_options(password: server.password, sslmode: 'require',
                                                       channel_binding: 'disable'))

      expect(connection.ssl?).to be(true)
    ensure
      connection&.close
    end

    it 'raises a ConnectionError when channel binding is required, but the server trusts the user' do
      expect { described_class.new(**server_options(sslmode: 'require', channel_binding: 'require')) }
        .to raise_error(PostgreSQL::ConnectionError, /server authenticated client without channel binding/)
    end
  end

  describe 'MD5 password authentication' do
    def md5_options(**) = server_options(user: server.md5_user, **)

    it 'logs in with the password' do
      connection = described_class.new(**md5_options(password: server.password))

      expect(connection.query('select current_user').rows).to eq([[server.md5_user]])
    ensure
      connection&.close
    end

    it 'raises InvalidPassword for the wrong password' do
      expect { described_class.new(**md5_options(password: 'wrong')) }
        .to raise_error(PostgreSQL::InvalidPassword, /password authentication failed/)
    end
  end

  describe 'TLS' do
    def ssl_in_use(connection) = connection.query('select ssl from pg_stat_ssl where pid = pg_backend_pid()').rows

    it 'uses TLS by default when the server offers it' do
      connection = described_class.new(**server_options)

      expect([connection.ssl?, ssl_in_use(connection)]).to eq([true, [['t']]])
    ensure
      connection&.close
    end

    it 'does not use TLS when sslmode is disable' do
      connection = described_class.new(**server_options(sslmode: 'disable'))

      expect([connection.ssl?, ssl_in_use(connection)]).to eq([false, [['f']]])
    ensure
      connection&.close
    end

    it 'does not use TLS over a Unix socket, even when it is required, like libpq' do
      connection = described_class.new(**server_options(host: server.socket_directory, sslmode: 'require'))

      expect(connection.ssl?).to be(false)
    ensure
      connection&.close
    end

    it 'raises a ConnectionError when TLS is required and the server refuses it' do
      refusing = TLSRefusingServer.new

      expect { described_class.new(**server_options(port: refusing.port, sslmode: 'require', connect_timeout: 2)) }
        .to raise_error(PostgreSQL::ConnectionError, /server does not support SSL, but SSL was required/)
    ensure
      refusing&.stop
    end

    describe 'checking the server certificate' do
      def connect(**) = described_class.new(**server_options(**))

      let(:missing_file) { File.join(server.directory, 'missing.crt') }

      it 'checks the certificate and host name with verify-full' do
        connection = connect(sslmode: 'verify-full')

        expect(connection.ssl?).to be(true)
      ensure
        connection&.close
      end

      it 'raises a ConnectionError with verify-full when the certificate is for another host' do
        expect { connect(host: 'localhost', sslmode: 'verify-full') }
          .to raise_error(PostgreSQL::ConnectionError,
                          /server certificate for "127\.0\.0\.1" does not match host name "localhost"/)
      end

      it 'checks the certificate but not the host name with verify-ca' do
        connection = connect(host: 'localhost', sslmode: 'verify-ca')

        expect(connection.ssl?).to be(true)
      ensure
        connection&.close
      end

      it 'raises a ConnectionError when an authority in sslrootcert did not sign the certificate' do
        expect { connect(sslmode: 'verify-ca', sslrootcert: server.certificates.unrelated_authority_path) }
          .to raise_error(PostgreSQL::ConnectionError, /certificate verify failed/)
      end

      it 'raises a ConnectionError when verifying without an sslrootcert file, in words like libpq\'s' do
        expect { connect(sslmode: 'verify-ca', sslrootcert: missing_file) }
          .to raise_error(PostgreSQL::ConnectionError, /root certificate file "#{missing_file}" does not exist/)
      end

      it 'checks the certificate with require when the sslrootcert file exists, like libpq' do
        expect { connect(sslmode: 'require', sslrootcert: server.certificates.unrelated_authority_path) }
          .to raise_error(PostgreSQL::ConnectionError, /certificate verify failed/)
      end

      it 'does not check the certificate with require when there is no sslrootcert file' do
        connection = connect(sslmode: 'require', sslrootcert: missing_file)

        expect(connection.ssl?).to be(true)
      ensure
        connection&.close
      end

      it "checks the certificate with the system's roots when sslrootcert is system" do
        expect { connect(sslrootcert: 'system') }
          .to raise_error(PostgreSQL::ConnectionError, /certificate verify failed/)
      end
    end

    describe 'client certificates' do
      def cert_options(**)
        server_options(user: server.cert_user,
                       sslcert: server.certificates.client_certificate_path,
                       sslkey: server.certificates.client_key_path,
                       sslmode: 'require',
                       **)
      end

      let(:missing_file) { File.join(server.directory, 'missing') }

      it 'logs in with a client certificate' do
        connection = described_class.new(**cert_options)

        expect(connection.query('select current_user').rows).to eq([[server.cert_user]])
      ensure
        connection&.close
      end

      it 'sends no certificate when the sslcert file does not exist' do
        expect { described_class.new(**cert_options(sslcert: missing_file)) }
          .to raise_error(PostgreSQL::ServerError, /connection requires a valid client certificate/)
      end

      it "raises a ConnectionError when there's a certificate but no key, in words like libpq's" do
        expect { described_class.new(**cert_options(sslkey: missing_file)) }
          .to raise_error(PostgreSQL::ConnectionError,
                          /certificate present, but not private key file "#{missing_file}"/)
      end

      it 'raises a ConnectionError when others can read the key file, like libpq' do
        open_key = File.join(server.directory, 'open.key')
        FileUtils.cp(server.certificates.client_key_path, open_key)
        File.chmod(0o644, open_key)

        expect { described_class.new(**cert_options(sslkey: open_key)) }
          .to raise_error(PostgreSQL::ConnectionError, /private key file "#{open_key}" has group or world access/)
      end
    end

    describe 'trying again, like libpq' do
      def connect(**) = described_class.new(**server_options(**))

      it 'tries TLS when the server rejects a connection without it and sslmode is allow' do
        connection = connect(user: server.tls_user, sslmode: 'allow')

        expect(connection.ssl?).to be(true)
      ensure
        connection&.close
      end

      it 'tries without TLS first when sslmode is allow' do
        connection = connect(sslmode: 'allow')

        expect(connection.ssl?).to be(false)
      ensure
        connection&.close
      end

      it 'tries without TLS when the server rejects a connection with it and sslmode is prefer' do
        connection = connect(user: server.plaintext_user, sslmode: 'prefer')

        expect(connection.ssl?).to be(false)
      ensure
        connection&.close
      end

      it 'tries without TLS when the certificate fails its check and sslmode is prefer' do
        connection = connect(sslmode: 'prefer', sslrootcert: server.certificates.unrelated_authority_path)

        expect(connection.ssl?).to be(false)
      ensure
        connection&.close
      end

      it "doesn't try without TLS when it is required" do
        expect { connect(user: server.plaintext_user, sslmode: 'require') }
          .to raise_error(PostgreSQL::ServerError, /pg_hba\.conf rejects connection/)
      end

      it "doesn't try TLS when sslmode is disable" do
        expect { connect(user: server.tls_user, sslmode: 'disable') }
          .to raise_error(PostgreSQL::ServerError, /pg_hba\.conf rejects connection/)
      end

      it 'raises SSLError when TLS fails' do
        expect { connect(sslmode: 'verify-ca', sslrootcert: server.certificates.unrelated_authority_path) }
          .to raise_error(PostgreSQL::SSLError, /certificate verify failed/)
      end
    end

    describe 'the TLS handshake' do
      # What the client says in its handshake with a stand-in server.
      def handshake(**)
        recording = TLSRecordingServer.new(server.certificates)
        begin
          described_class.new(**server_options(port: recording.port, connect_timeout: 2, **))
        rescue PostgreSQL::ConnectionError
          # The stand-in hangs up after the handshake.
        end
        recording.stop
      end

      it 'sends the host name with SNI' do
        expect(handshake(host: 'localhost').server_name).to eq('localhost')
      end

      it 'sends no SNI when sslsni is "0"' do
        expect(handshake(host: 'localhost', sslsni: '0').server_name).to be_nil
      end

      it 'sends no SNI for an IP address, like libpq' do
        expect(handshake(host: '127.0.0.1').server_name).to be_nil
      end

      it 'asks for the postgresql ALPN protocol, like libpq' do
        expect(handshake.alpn_protocols).to eq(['postgresql'])
      end

      it 'asks with an SSLRequest first by default' do
        expect(handshake).not_to be_direct
      end

      it 'starts TLS straight away when sslnegotiation is direct' do
        expect(handshake(sslnegotiation: 'direct', sslmode: 'require')).to be_direct
      end
    end

    describe 'direct TLS' do
      def direct_options(**) = server_options(sslnegotiation: 'direct', sslmode: 'verify-full', **)

      it 'connects to the server with TLS from the start' do
        connection = described_class.new(**direct_options)

        expect(connection.query('select ssl from pg_stat_ssl where pid = pg_backend_pid()').rows).to eq([['t']])
      ensure
        connection&.close
      end

      it "raises SSLError, in libpq's words, when the server doesn't agree to the postgresql ALPN protocol" do
        recording = TLSRecordingServer.new(server.certificates, alpn: false)

        expect { described_class.new(**direct_options(port: recording.port, sslmode: 'require', connect_timeout: 2)) }
          .to raise_error(PostgreSQL::SSLError, /without ALPN protocol negotiation/)
      ensure
        recording&.stop
      end
    end

    # What the client sends after a server without TLS refuses it: the
    # protocol version from its StartupMessage, or nil.
    def protocol_version_after_refusal(sslmode)
      refusing = TLSRefusingServer.new
      begin
        described_class.new(**server_options(port: refusing.port, sslmode:, connect_timeout: 2))
      rescue PostgreSQL::ConnectionError
        # The stand-in hangs up after the StartupMessage.
      end
      refusing.stop.received&.byteslice(4, 4)&.unpack1('l>')
    end

    it 'carries on unencrypted when the server refuses TLS and sslmode is prefer' do
      expect(protocol_version_after_refusal('prefer')).to eq(PostgreSQL::Protocol::VERSION_3_0)
    end
  end

  it 'connects over a Unix socket' do
    connection = described_class.new(**server_options(host: server.socket_directory))

    expect(connection.transaction_status).to eq(:idle)
  ensure
    connection&.close
  end

  it 'raises a ConnectionError, naming the socket, when there is no socket' do
    expect { described_class.new(**server_options(host: '/nonexistent')) }
      .to raise_error(PostgreSQL::ConnectionError, %r{socket "/nonexistent/\.s\.PGSQL\.\d+"})
  end

  it 'raises a ConnectionError when nothing is listening' do
    listener = TCPServer.new('127.0.0.1', 0)
    port = listener.addr[1]
    listener.close

    expect { described_class.new(**server_options(port:)) }
      .to raise_error(PostgreSQL::ConnectionError, /127\.0\.0\.1:#{port}/)
  end

  # Accepts one connection on listener, reads what the client sends, resets
  # the connection, then stops listening.
  def reset_connection(listener)
    Thread.new do
      client = listener.accept
      client.readpartial(1024)
      client.setsockopt(Socket::SOL_SOCKET, Socket::SO_LINGER, [1, 0].pack('ii'))
      client.close
    ensure
      listener.close
    end
  end

  it 'raises a ConnectionError when the server resets the connection' do
    listener = TCPServer.new('127.0.0.1', 0)
    resetter = reset_connection(listener)

    expect { described_class.new(**server_options(port: listener.addr[1], sslmode: 'disable', connect_timeout: 2)) }
      .to raise_error(PostgreSQL::ConnectionError, /server closed the connection unexpectedly/)
  ensure
    resetter&.join(5)
  end

  # Accepts one connection on listener, agrees to TLS, then says nothing more
  # until the client hangs up.
  def go_quiet_after_agreeing_to_tls(listener)
    Thread.new do
      client = listener.accept
      client.read(8)
      client.write('S')
      client.read
    ensure
      client&.close
      listener.close
    end
  end

  it 'gives up after connect_timeout when the server agrees to TLS, then goes quiet' do
    listener = TCPServer.new('127.0.0.1', 0)
    quiet = go_quiet_after_agreeing_to_tls(listener)

    expect { described_class.new(**server_options(port: listener.addr[1], sslmode: 'require', connect_timeout: 1)) }
      .to raise_error(PostgreSQL::ConnectionError, /timeout expired/)
  ensure
    quiet&.join(5)
  end

  it 'gives up after connect_timeout when the server never answers startup' do
    listener = TCPServer.new('127.0.0.1', 0)
    port = listener.addr[1]

    expect { described_class.new(**server_options(port:, connect_timeout: 1)) }
      .to raise_error(PostgreSQL::ConnectionError, /127\.0\.0\.1:#{port} failed: timeout expired/)
  ensure
    listener&.close
  end
end
