# frozen_string_literal: true

module PostgreSQL
  ConnectionSettings = Data.define(
    :application_name,
    :connect_timeout,
    :database,
    :host,
    :password,
    :port,
    :sslcert,
    :sslkey,
    :sslmode,
    :sslrootcert,
    :user
  )

  # Where to connect, and as whom. Built from keyword options, a
  # postgresql:// URL, or both; keyword options win over the URL. Missing
  # values get libpq's defaults.
  #
  # A host that starts with "/" is a directory holding the server's Unix
  # socket, as in libpq.
  class ConnectionSettings
    DEFAULTS = {
      application_name: nil,
      connect_timeout: nil,
      database: nil,
      host: nil,
      password: nil,
      port: 5432,
      sslcert: nil,
      sslkey: nil,
      sslmode: nil,
      sslrootcert: nil,
      user: nil
    }.freeze

    # libpq's environment variables for the members, read as defaults.
    ENVIRONMENT_VARIABLES = {
      application_name: 'PGAPPNAME',
      connect_timeout: 'PGCONNECT_TIMEOUT',
      database: 'PGDATABASE',
      host: 'PGHOST',
      password: 'PGPASSWORD',
      port: 'PGPORT',
      sslcert: 'PGSSLCERT',
      sslkey: 'PGSSLKEY',
      sslmode: 'PGSSLMODE',
      sslrootcert: 'PGSSLROOTCERT',
      user: 'PGUSER'
    }.freeze

    # Where PostgreSQL builds put their Unix sockets: Debian and others, then
    # PostgreSQL's own default. libpq has one of these compiled in; we look for
    # a socket in each, and fall back to the last.
    SOCKET_DIRECTORIES = %w[/run/postgresql /var/run/postgresql /tmp].freeze

    # libpq's sslmode values, from least to most secure.
    SSL_MODES = %w[disable allow prefer require verify-ca verify-full].freeze

    # The sslrootcert that means the system's trusted roots.
    SYSTEM_ROOTS = 'system'

    # Options are the members: application_name, connect_timeout, database,
    # host, password, port, sslcert, sslkey, sslmode, sslrootcert, user.
    # Unknown options raise ArgumentError.
    #
    # connect_timeout is the most seconds to spend connecting, startup
    # included. nil, zero or less waits indefinitely, as in libpq.
    #
    # sslcert and sslkey are the files of a client certificate and its key,
    # sent if the certificate file exists. By default they're
    # ~/.postgresql/postgresql.crt and postgresql.key.
    #
    # sslmode is one of libpq's SSL_MODES, and "prefer" by default, as in
    # libpq.
    #
    # sslrootcert is a file of certificate authorities to check the server's
    # certificate with, ~/.postgresql/root.crt by default; or "system", for
    # the system's trusted roots, which makes sslmode verify-full by default.
    #
    # As in libpq, options win over the URL, which wins over environment
    # variables (PGHOST, PGPORT, PGUSER, PGPASSWORD, PGDATABASE, PGAPPNAME,
    # PGCONNECT_TIMEOUT, PGSSLCERT, PGSSLKEY, PGSSLMODE, PGSSLROOTCERT). Pass an
    # environment other than ENV to read them, USER and HOME from elsewhere.
    def initialize(environment: ENV, url: nil, **options)
      url_options = url ? ConnectionURL.new(url).options : {}
      settings = DEFAULTS.merge(environment_options(environment), url_options, options.compact)
      super(**settings, **checked(settings, environment))
    end

    # Like Data's, but with the password filtered out, so it doesn't end up in
    # logs or error reports.
    def inspect
      shown = to_h.transform_values(&:inspect)
      shown[:password] = '[FILTERED]' if password
      "#<data #{self.class.name} #{shown.map { |name, value| "#{name}=#{value}" }.join(', ')}>"
    end
    alias to_s inspect

    # Where the server is, for messages: host:port, or the socket's path.
    def address = unix_socket? ? "socket \"#{socket_path}\"" : "#{host}:#{port}"

    # The Unix socket's path, or nil for a TCP host.
    def socket_path = (File.join(host, ".s.PGSQL.#{port}") if unix_socket?)

    # The StartupMessage parameters for these settings.
    def startup_parameters = { user:, database:, application_name: }.compact

    def unix_socket? = host.start_with?('/')

    private

    # The settings that need converting, checking or defaulting from others.
    def checked(settings, environment)
      port = Integer(settings[:port])
      user = settings[:user] || default_user(environment)
      {
        connect_timeout: time_limit(settings[:connect_timeout]),
        database: settings[:database] || user,
        host: settings[:host] || default_host(port),
        port:,
        user:,
        **checked_ssl(settings, environment)
      }
    end

    def checked_ssl(settings, environment)
      {
        sslcert: settings[:sslcert] || postgresql_file(environment, 'postgresql.crt'),
        sslkey: settings[:sslkey] || postgresql_file(environment, 'postgresql.key'),
        sslmode: ssl_mode(settings[:sslmode], sslrootcert: settings[:sslrootcert]),
        sslrootcert: settings[:sslrootcert] || postgresql_file(environment, 'root.crt')
      }
    end

    # A file in ~/.postgresql, where libpq looks for TLS files by default.
    # HOME comes first, as in libpq.
    def postgresql_file(environment, name)
      home = environment.fetch('HOME') { Dir.home }
      File.join(home, '.postgresql', name)
    end

    def default_host(port)
      SOCKET_DIRECTORIES.find { File.socket?(File.join(it, ".s.PGSQL.#{port}")) } || SOCKET_DIRECTORIES.last
    end

    def default_user(environment)
      environment.fetch('USER') { raise ArgumentError, 'no user given, and USER is not set' }
    end

    # Empty variables count as unset: libpq reads them, then treats an empty
    # host, port, user or database as missing.
    def environment_options(environment)
      options = ENVIRONMENT_VARIABLES.transform_values { environment[it] }
      options.reject { |_name, value| value.nil? || value.empty? }
    end

    # With the system's roots, anyone can get a certificate the server's
    # could be swapped for, so only verify-full is safe, as in libpq.
    def ssl_mode(value, sslrootcert:)
      system_roots = sslrootcert == SYSTEM_ROOTS
      mode = (value || (system_roots ? 'verify-full' : 'prefer')).to_s
      raise ArgumentError, "invalid sslmode value: #{mode.inspect}" unless SSL_MODES.include?(mode)
      return mode unless system_roots && mode != 'verify-full'

      raise ArgumentError, "weak sslmode #{mode.inspect} may not be used with sslrootcert=system (use \"verify-full\")"
    end

    # Whole seconds, or nil for no limit.
    def time_limit(value)
      return if value.nil?

      seconds = Integer(value)
      seconds if seconds.positive?
    end
  end
end
