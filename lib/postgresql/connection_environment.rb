# frozen_string_literal: true

module PostgreSQL
  # What ConnectionSettings take from the environment, as libpq does: its
  # PG* variables as default options, the user from USER, and the home
  # directory that ~/.postgresql is in.
  class ConnectionEnvironment
    # libpq's environment variables for the settings, read as defaults.
    VARIABLES = {
      application_name: 'PGAPPNAME',
      channel_binding: 'PGCHANNELBINDING',
      connect_timeout: 'PGCONNECT_TIMEOUT',
      database: 'PGDATABASE',
      host: 'PGHOST',
      max_protocol_version: 'PGMAXPROTOCOLVERSION',
      min_protocol_version: 'PGMINPROTOCOLVERSION',
      passfile: 'PGPASSFILE',
      password: 'PGPASSWORD',
      port: 'PGPORT',
      service: 'PGSERVICE',
      servicefile: 'PGSERVICEFILE',
      sslcert: 'PGSSLCERT',
      sslkey: 'PGSSLKEY',
      sslmode: 'PGSSLMODE',
      sslnegotiation: 'PGSSLNEGOTIATION',
      sslrootcert: 'PGSSLROOTCERT',
      sslsni: 'PGSSLSNI',
      target_session_attrs: 'PGTARGETSESSIONATTRS',
      user: 'PGUSER'
    }.freeze

    # variables is ENV, or a Hash standing in for it.
    def initialize(variables)
      @variables = variables
    end

    # Options from the PG* variables that are set. Empty variables count as
    # unset: libpq reads them, then treats an empty host, port, user or
    # database as missing.
    def options
      options = VARIABLES.transform_values { @variables[it] }
      options.reject { |_name, value| value.nil? || value.empty? }
    end

    # A file in the home directory, like ~/.pgpass. HOME comes first, as in
    # libpq.
    def home_file(name)
      home = @variables.fetch('HOME') { Dir.home }
      File.join(home, name)
    end

    # A file in ~/.postgresql, where libpq looks for TLS files by default.
    def postgresql_file(name) = home_file(File.join('.postgresql', name))

    # Where the system's pg_service.conf is, from PGSYSCONFDIR, or nil.
    def system_config_directory
      directory = @variables['PGSYSCONFDIR']
      directory unless directory.nil? || directory.empty?
    end

    def user = @variables.fetch('USER') { raise ArgumentError, 'no user given, and USER is not set' }
  end
end
