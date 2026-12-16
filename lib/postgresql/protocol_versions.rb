# frozen_string_literal: true

module PostgreSQL
  # The protocol version settings of ConnectionSettings, checked and given
  # libpq's defaults: min_protocol_version and max_protocol_version.
  class ProtocolVersions
    # libpq's values, and the versions they mean, as encoded in
    # StartupMessage. 3.1 was never used.
    CODES = {
      '3.0' => Protocol::VERSION_3_0,
      '3.2' => Protocol::VERSION_3_2,
      'latest' => Protocol::VERSION_3_2
    }.freeze

    # options are the settings so far, which can leave either out.
    def initialize(options)
      @options = options
    end

    def to_h
      minimum = checked(:min_protocol_version, @options[:min_protocol_version] || '3.0')
      maximum = checked(:max_protocol_version, @options[:max_protocol_version] || default_maximum(minimum))
      if CODES.fetch(minimum) > CODES.fetch(maximum)
        raise ArgumentError, "min_protocol_version #{minimum.inspect} is greater than max_protocol_version " \
                             "#{maximum.inspect}"
      end

      { min_protocol_version: minimum, max_protocol_version: maximum }
    end

    private

    def checked(name, value)
      version = value.to_s
      return version if CODES.key?(version)

      raise ArgumentError, "invalid #{name} value: #{version.inspect}"
    end

    # 3.0, for servers and poolers that don't know newer versions, unless
    # the minimum is newer, as in libpq.
    def default_maximum(minimum) = CODES.fetch(minimum) > Protocol::VERSION_3_0 ? 'latest' : '3.0'
  end
end
