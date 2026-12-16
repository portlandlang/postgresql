# frozen_string_literal: true

require 'uri'

module PostgreSQL
  ConnectionSettings = Data.define(
    :application_name,
    :connect_timeout,
    :database,
    :host,
    :password,
    :port,
    :sslmode,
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
      sslmode: 'prefer',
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
      sslmode: 'PGSSLMODE',
      user: 'PGUSER'
    }.freeze

    # Where PostgreSQL builds put their Unix sockets: Debian and others, then
    # PostgreSQL's own default. libpq has one of these compiled in; we look for
    # a socket in each, and fall back to the last.
    SOCKET_DIRECTORIES = %w[/run/postgresql /var/run/postgresql /tmp].freeze

    # libpq's sslmode values, from least to most secure.
    SSL_MODES = %w[disable allow prefer require verify-ca verify-full].freeze

    URL_PARAMETERS = %w[application_name connect_timeout host password port sslmode].freeze
    URL_SCHEMES    = %w[postgres postgresql].freeze

    # Options are the members: application_name, connect_timeout, database,
    # host, password, port, sslmode, user. Unknown options raise
    # ArgumentError.
    #
    # connect_timeout is the most seconds to spend connecting, startup
    # included. nil, zero or less waits indefinitely, as in libpq.
    #
    # sslmode is one of libpq's SSL_MODES, and "prefer" by default, as in
    # libpq.
    #
    # As in libpq, options win over the URL, which wins over environment
    # variables (PGHOST, PGPORT, PGUSER, PGPASSWORD, PGDATABASE, PGAPPNAME,
    # PGCONNECT_TIMEOUT, PGSSLMODE). Pass an environment other than ENV to read
    # them, and USER, from elsewhere.
    def initialize(environment: ENV, url: nil, **options)
      settings = DEFAULTS.merge(environment_options(environment), url_options(url).compact, options.compact)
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
        sslmode: ssl_mode(settings[:sslmode]),
        user:
      }
    end

    def default_host(port)
      SOCKET_DIRECTORIES.find { File.socket?(File.join(it, ".s.PGSQL.#{port}")) } || SOCKET_DIRECTORIES.last
    end

    def decode(component)
      return if component.nil? || component.empty?

      URI.decode_uri_component(component)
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

    def query_options(query)
      parameters = URI.decode_www_form(query.to_s).to_h
      unsupported = parameters.keys - URL_PARAMETERS
      raise ArgumentError, "unsupported URL parameters: #{unsupported.join(', ')}" if unsupported.any?

      parameters.transform_keys(&:to_sym)
    end

    def parse_url(url)
      uri = URI.parse(url)
      return uri if URL_SCHEMES.include?(uri.scheme)

      raise ArgumentError, "expected a postgresql:// or postgres:// URL, got #{uri.scheme}://"
    end

    def ssl_mode(value)
      mode = value.to_s
      return mode if SSL_MODES.include?(mode)

      raise ArgumentError, "invalid sslmode value: #{mode.inspect}"
    end

    # Whole seconds, or nil for no limit.
    def time_limit(value)
      return if value.nil?

      seconds = Integer(value)
      seconds if seconds.positive?
    end

    def url_options(url)
      return {} if url.nil?

      uri = parse_url(url)
      from_authority = {
        database: decode(uri.path.delete_prefix('/')),
        host: decode(uri.hostname),
        password: decode(uri.password),
        port: uri.port,
        user: decode(uri.user)
      }
      from_authority.compact.merge(query_options(uri.query))
    end
  end
end
