# frozen_string_literal: true

require 'uri'

module PostgreSQL
  ConnectionSettings = Data.define(:application_name, :database, :host, :port, :user)

  # Where to connect, and as whom. Built from keyword options, a
  # postgresql:// URL, or both; keyword options win over the URL. Missing
  # values get libpq's defaults.
  class ConnectionSettings
    DEFAULTS = {
      application_name: nil,
      database: nil,
      host: 'localhost',
      port: 5432,
      user: nil
    }.freeze

    URL_PARAMETERS = %w[application_name].freeze
    URL_SCHEMES    = %w[postgres postgresql].freeze

    # Options are the members: application_name, database, host, port, user.
    # Unknown options raise ArgumentError.
    def initialize(url: nil, **options)
      settings = DEFAULTS.merge(url_options(url).compact, options.compact)
      user = settings[:user] || default_user
      super(**settings, database: settings[:database] || user, port: Integer(settings[:port]), user:)
    end

    # The StartupMessage parameters for these settings.
    def startup_parameters = { user:, database:, application_name: }.compact

    private

    def decode(component)
      return if component.nil? || component.empty?

      URI.decode_uri_component(component)
    end

    def default_user
      ENV.fetch('USER') { raise ArgumentError, 'no user given, and USER is not set' }
    end

    def query_options(query)
      parameters = URI.decode_www_form(query.to_s).to_h
      unsupported = parameters.keys - URL_PARAMETERS
      raise ArgumentError, "unsupported URL parameters: #{unsupported.join(', ')}" if unsupported.any?

      { application_name: parameters['application_name'] }
    end

    def parse_url(url)
      uri = URI.parse(url)
      return uri if URL_SCHEMES.include?(uri.scheme)

      raise ArgumentError, "expected a postgresql:// or postgres:// URL, got #{uri.scheme}://"
    end

    def url_options(url)
      return {} if url.nil?

      uri = parse_url(url)
      {
        database: decode(uri.path.delete_prefix('/')),
        host: decode(uri.hostname),
        port: uri.port,
        user: decode(uri.user),
        **query_options(uri.query)
      }
    end
  end
end
