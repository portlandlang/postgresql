# frozen_string_literal: true

require 'uri'

module PostgreSQL
  # A postgresql:// (or postgres://) URL, as ConnectionSettings options:
  # user, password, host, port and database from its parts, and others from
  # its query parameters. Percent-encoded parts are decoded, so a host can be
  # a Unix socket directory (%2Ftmp).
  class ConnectionURL
    PARAMETERS = %w[
      application_name
      channel_binding
      connect_timeout
      host
      max_protocol_version
      min_protocol_version
      passfile
      password
      port
      service
      servicefile
      sslcert
      sslkey
      sslmode
      sslnegotiation
      sslrootcert
      sslsni
      target_session_attrs
    ].freeze
    SCHEMES = %w[postgres postgresql].freeze

    # The URL can have several hosts, comma-separated, each with or without a
    # port, as in libpq.
    def initialize(url)
      @hosts = URLHosts.new(url)
      @uri = URI.parse(@hosts.url)
      return if SCHEMES.include?(@uri.scheme)

      raise ArgumentError, "expected a postgresql:// or postgres:// URL, got #{@uri.scheme}://"
    end

    # The options the URL gives; it leaves out the parts it doesn't have.
    # Unsupported query parameters raise ArgumentError.
    def options
      from_authority = {
        database: decode(@uri.path.delete_prefix('/')),
        host: decode(@uri.hostname),
        password: decode(@uri.password),
        port: @uri.port,
        user: decode(@uri.user)
      }
      from_authority.merge(@hosts.options).compact.merge(query_options)
    end

    private

    def decode(component)
      return if component.nil? || component.empty?

      URI.decode_uri_component(component)
    end

    def query_options
      parameters = URI.decode_www_form(@uri.query.to_s).to_h
      unsupported = parameters.keys - PARAMETERS
      raise ArgumentError, "unsupported URL parameters: #{unsupported.join(', ')}" if unsupported.any?

      parameters.transform_keys(&:to_sym)
    end
  end
end
