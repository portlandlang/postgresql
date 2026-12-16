# frozen_string_literal: true

module PostgreSQL
  # One server to try: a host name, IP address or Unix socket directory, and
  # a port.
  Server = Data.define(:host, :port)

  # The servers to try, in order, from host and port settings that can each
  # be a comma-separated list, as in libpq. One port goes with every host;
  # otherwise there's a port for each. An empty host is the default Unix
  # socket directory, and an empty port is 5432.
  class ServerList
    DEFAULT_PORT = 5432

    # Where PostgreSQL builds put their Unix sockets: Debian and others, then
    # PostgreSQL's own default. libpq has one of these compiled in; we look
    # for a socket in each, and fall back to the last.
    SOCKET_DIRECTORIES = %w[/run/postgresql /var/run/postgresql /tmp].freeze

    # host is a String, or nil for the default. port is an Integer, a
    # String, or nil for 5432.
    def initialize(host:, port:)
      @hosts = host.to_s.split(',', -1).map(&:strip)
      @hosts = [''] if @hosts.empty?
      @ports = port.to_s.split(',', -1).map { port_number(it.strip) }
    end

    def servers
      @hosts.zip(ports).map { |host, port| Server.new(host: host.empty? ? default_host(port) : host, port:) }
    end

    private

    # A port for each host.
    def ports
      return [DEFAULT_PORT] * @hosts.size if @ports.empty?
      return @ports * @hosts.size if @ports.one?
      return @ports if @ports.size == @hosts.size

      raise ArgumentError, "could not match #{@ports.size} port numbers to #{@hosts.size} hosts"
    end

    def port_number(text)
      return DEFAULT_PORT if text.empty?

      Integer(text, 10)
    rescue ArgumentError
      raise ArgumentError, "invalid port number: #{text.inspect}"
    end

    def default_host(port)
      SOCKET_DIRECTORIES.find { File.socket?(File.join(it, ".s.PGSQL.#{port}")) } || SOCKET_DIRECTORIES.last
    end
  end
end
