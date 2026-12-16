# frozen_string_literal: true

require 'uri'

module PostgreSQL
  # The hosts in a postgresql:// URL with several, like
  # postgresql://one:5432,two:5433/shop, which URI can't parse. It takes the
  # host list out of the URL's authority, leaving one placeholder host for
  # URI to parse the rest around.
  class URLHosts
    PLACEHOLDER = 'placeholder'

    # The URL for URI to parse: with one placeholder host if it had several,
    # or as it was.
    attr_reader :url

    def initialize(url)
      @url = url
      @entries = nil
      split(url)
    end

    # host and port lists, comma-separated, for a URL with several hosts.
    # Empty for a URL with one. A host without a port has an empty one,
    # which means 5432.
    def options
      return {} unless @entries

      { host: @entries.map(&:first).join(','), port: @entries.map(&:last).join(',') }
    end

    private

    def split(url)
      start = url.index('://')
      return if start.nil?

      start += 3
      finish = ['/', '?', '#'].filter_map { url.index(it, start) }.min || url.size
      authority = url[start...finish]
      userinfo, at, hosts = authority.rpartition('@')
      return unless hosts.include?(',')

      @entries = hosts.split(',', -1).map { entry(it) }
      @url = "#{url[0...start]}#{userinfo}#{at}#{PLACEHOLDER}#{url[finish..]}"
    end

    # host:port, [ipv6]:port, or a host alone, as [host, port].
    def entry(text)
      if text.start_with?('[')
        close = text.index(']') || raise(ArgumentError, "invalid host in URL: #{text.inspect}")
        return [text[1...close], text[(close + 1)..].delete_prefix(':')]
      end

      host, _colon, port = text.partition(':')
      [URI.decode_uri_component(host), port]
    end
  end
end
