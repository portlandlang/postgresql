# frozen_string_literal: true

module PostgreSQL
  ConnectionSettings = Data.define(
    :application_name,
    :channel_binding,
    :connect_timeout,
    :database,
    :host,
    :max_protocol_version,
    :min_protocol_version,
    :passfile,
    :password,
    :port,
    :service,
    :servicefile,
    :sslcert,
    :sslkey,
    :sslmode,
    :sslnegotiation,
    :sslrootcert,
    :sslsni,
    :target_session_attrs,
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
      channel_binding: nil,
      connect_timeout: nil,
      database: nil,
      host: nil,
      max_protocol_version: nil,
      min_protocol_version: nil,
      passfile: nil,
      password: nil,
      port: 5432,
      service: nil,
      servicefile: nil,
      sslcert: nil,
      sslkey: nil,
      sslmode: nil,
      sslnegotiation: nil,
      sslrootcert: nil,
      sslsni: nil,
      target_session_attrs: nil,
      user: nil
    }.freeze

    # Options are the members: application_name, channel_binding,
    # connect_timeout, database, host, max_protocol_version,
    # min_protocol_version, passfile, password, port, service, servicefile,
    # sslcert, sslkey, sslmode, sslnegotiation, sslrootcert, sslsni,
    # target_session_attrs, user. Unknown options raise ArgumentError.
    #
    # host and port can be comma-separated lists, of servers to try in
    # order, as in libpq. A port list has one port for each host, or one for
    # all of them.
    #
    # channel_binding is libpq's: "prefer" (the default) binds SCRAM
    # authentication to the TLS connection when it can, "require" fails when
    # it can't, and "disable" never does.
    #
    # connect_timeout is the most seconds to spend connecting, startup
    # included. nil, zero or less waits indefinitely, as in libpq.
    #
    # min_protocol_version and max_protocol_version are "3.0", "3.2" or
    # "latest", as in libpq. The maximum is what's asked for: 3.0 by
    # default, for servers and poolers that don't know newer versions, or
    # the latest if the minimum is newer. The connection fails if the server
    # only supports a version below the minimum.
    #
    # passfile is a PasswordFile to look the password up in when the server
    # asks for one and none was given, ~/.pgpass by default, as in libpq.
    #
    # service names a section of a connection service file to take settings
    # from; see ConnectionService for where it's looked for. servicefile is
    # the user's service file, ~/.pg_service.conf by default.
    #
    # sslcert and sslkey are the files of a client certificate and its key,
    # sent if the certificate file exists. By default they're
    # ~/.postgresql/postgresql.crt and postgresql.key.
    #
    # sslmode is one of libpq's SSLOptions::MODES, and "prefer" by default,
    # as in libpq.
    #
    # sslnegotiation is "postgres" to ask for TLS with an SSLRequest first, as
    # libpq does by default, or "direct" to start TLS straight away (with
    # sslmode require or stronger).
    #
    # sslrootcert is a file of certificate authorities to check the server's
    # certificate with, ~/.postgresql/root.crt by default; or "system", for
    # the system's trusted roots, which makes sslmode verify-full by default.
    #
    # sslsni is "1" (or true) to send the host name with SNI, as libpq does by
    # default, or "0" (or false) not to. It's never sent for an IP address.
    #
    # target_session_attrs is the kind of session to accept, "any" by
    # default; see TargetSessionAttrs. A server whose session isn't is passed
    # over for the next.
    #
    # As in libpq, options win over the URL, which wins over the service,
    # which wins over environment variables (PGHOST, PGPORT, PGUSER,
    # PGPASSWORD, PGDATABASE, PGAPPNAME, PGCHANNELBINDING, PGCONNECT_TIMEOUT,
    # PGMAXPROTOCOLVERSION, PGMINPROTOCOLVERSION, PGPASSFILE, PGSERVICE,
    # PGSERVICEFILE, PGSSLCERT, PGSSLKEY, PGSSLMODE, PGSSLNEGOTIATION,
    # PGSSLROOTCERT, PGSSLSNI, PGTARGETSESSIONATTRS). Pass an environment other than ENV to read
    # them, USER, HOME and PGSYSCONFDIR from elsewhere.
    def initialize(environment: ENV, url: nil, **options)
      environment = ConnectionEnvironment.new(environment)
      url_options = url ? ConnectionURL.new(url).options : {}
      given = environment.options.merge(url_options, options.compact)
      service = ConnectionService.new(given[:service], servicefile: given[:servicefile], environment:)
      settings = DEFAULTS.merge(environment.options, service.options, url_options, options.compact)
      super(**settings, **checked(settings, environment), **ProtocolVersions.new(settings).to_h)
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

    # These settings for just server, one of #servers, with nothing else
    # looked up again.
    def for_server(server) = self.class.new(environment: {}, **to_h, host: server.host, port: server.port, service: nil)

    # The servers to try, in order: a Server for each host.
    def servers = ServerList.new(host:, port:).servers

    # The protocol version to ask for, encoded as in StartupMessage.
    def protocol_version = ProtocolVersions::CODES.fetch(max_protocol_version)

    # The oldest protocol version to accept, encoded as in StartupMessage.
    def minimum_protocol_version = ProtocolVersions::CODES.fetch(min_protocol_version)

    # The StartupMessage parameters for these settings.
    def startup_parameters = { user:, database:, application_name: }.compact

    def unix_socket? = host.start_with?('/')

    private

    # The settings that need converting, checking or defaulting from others.
    def checked(settings, environment)
      {
        connect_timeout: time_limit(settings[:connect_timeout]),
        passfile: settings[:passfile] || environment.home_file('.pgpass'),
        target_session_attrs: TargetSessionAttrs.new(settings[:target_session_attrs]).value,
        **identity(settings, environment),
        **server_settings(settings),
        **SSLOptions.new(settings, environment:).to_h
      }
    end

    # host and port, with defaults filled in. With several servers, each is
    # a comma-separated list; with one, port is an Integer.
    def server_settings(settings)
      servers = ServerList.new(host: settings[:host], port: settings[:port]).servers
      ports = servers.map(&:port)
      { host: servers.map(&:host).join(','), port: ports.one? ? ports.first : ports.join(',') }
    end

    # The user, from USER by default, and the database, named after the user
    # by default, as in libpq.
    def identity(settings, environment)
      user = settings[:user] || environment.user
      { database: settings[:database] || user, user: }
    end

    # Whole seconds, or nil for no limit.
    def time_limit(value)
      return if value.nil?

      seconds = Integer(value)
      seconds if seconds.positive?
    end
  end
end
