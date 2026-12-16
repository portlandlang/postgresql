# frozen_string_literal: true

module PostgreSQL
  # The TLS settings of ConnectionSettings, checked and given libpq's
  # defaults: channel_binding, sslcert, sslkey, sslmode, sslnegotiation,
  # sslrootcert and sslsni.
  class SSLOptions
    # libpq's channel_binding values.
    CHANNEL_BINDINGS = %w[disable prefer require].freeze

    # libpq's sslmode values, from least to most secure.
    MODES = %w[disable allow prefer require verify-ca verify-full].freeze

    # libpq's sslnegotiation values: ask with an SSLRequest first, or start
    # TLS straight away.
    NEGOTIATIONS = %w[postgres direct].freeze

    # The sslrootcert that means the system's trusted roots.
    SYSTEM_ROOTS = 'system'

    # options are the settings so far, which can leave any of these out.
    # environment is a ConnectionEnvironment, for the files in
    # ~/.postgresql.
    def initialize(options, environment:)
      @options = options
      @environment = environment
    end

    def to_h
      {
        channel_binding:,
        sslcert: @options[:sslcert] || @environment.postgresql_file('postgresql.crt'),
        sslkey: @options[:sslkey] || @environment.postgresql_file('postgresql.key'),
        sslmode: mode,
        sslnegotiation: negotiation,
        sslrootcert: @options[:sslrootcert] || @environment.postgresql_file('root.crt'),
        sslsni: server_name_indication
      }
    end

    private

    def channel_binding
      binding = (@options[:channel_binding] || 'prefer').to_s
      return binding if CHANNEL_BINDINGS.include?(binding)

      raise ArgumentError, "invalid channel_binding value: #{binding.inspect}"
    end

    # With the system's roots, anyone can get a certificate the server's
    # could be swapped for, so only verify-full is safe, as in libpq.
    def mode
      system_roots = @options[:sslrootcert] == SYSTEM_ROOTS
      mode = (@options[:sslmode] || (system_roots ? 'verify-full' : 'prefer')).to_s
      raise ArgumentError, "invalid sslmode value: #{mode.inspect}" unless MODES.include?(mode)
      return mode unless system_roots && mode != 'verify-full'

      raise ArgumentError, "weak sslmode #{mode.inspect} may not be used with sslrootcert=system (use \"verify-full\")"
    end

    # Direct TLS can't fall back to no TLS, so as in libpq, it needs an
    # sslmode that wouldn't either.
    def negotiation
      negotiation = (@options[:sslnegotiation] || 'postgres').to_s
      unless NEGOTIATIONS.include?(negotiation)
        raise ArgumentError, "invalid sslnegotiation value: #{negotiation.inspect}"
      end
      return negotiation unless negotiation == 'direct' && %w[disable allow prefer].include?(mode)

      raise ArgumentError, "weak sslmode #{mode.inspect} may not be used with sslnegotiation=direct " \
                           '(use "require", "verify-ca", or "verify-full")'
    end

    def server_name_indication
      case @options[:sslsni]
      when nil, true, '1' then '1'
      when false, '0'     then '0'
      else raise ArgumentError, "invalid sslsni value: #{@options[:sslsni].inspect}"
      end
    end
  end
end
