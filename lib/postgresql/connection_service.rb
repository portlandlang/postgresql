# frozen_string_literal: true

module PostgreSQL
  # A named connection service's settings, from the user's service file, or
  # else the system's, as libpq finds them. The user's is servicefile,
  # PGSERVICEFILE, or ~/.pg_service.conf; the system's is pg_service.conf in
  # PGSYSCONFDIR, if that's set. (libpq also has a directory compiled in.)
  class ConnectionService
    # name is the service's, or nil for none. servicefile is the user's
    # service file, if given. environment is a ConnectionEnvironment.
    def initialize(name, servicefile:, environment:)
      @name = name
      @servicefile = servicefile
      @environment = environment
    end

    # The service's settings, as ConnectionSettings options; none without
    # a service. Raises ArgumentError if neither file defines it.
    def options
      return {} if @name.nil?

      files.each do |path|
        options = ServiceFile.new(path).options_for(@name)
        return options if options
      end
      raise ArgumentError, "definition of service \"#{@name}\" not found"
    end

    private

    def files
      user_file = @servicefile || @environment.home_file('.pg_service.conf')
      system_directory = @environment.system_config_directory
      [user_file, (File.join(system_directory, 'pg_service.conf') if system_directory)].compact
    end
  end
end
