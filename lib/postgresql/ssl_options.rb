# frozen_string_literal: true

module PostgreSQL
  # The TLS settings of ConnectionSettings, checked and given libpq's
  # defaults: sslcert, sslkey, sslmode, sslrootcert and sslsni.
  class SSLOptions
    # libpq's sslmode values, from least to most secure.
    MODES = %w[disable allow prefer require verify-ca verify-full].freeze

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
        sslcert: @options[:sslcert] || @environment.postgresql_file('postgresql.crt'),
        sslkey: @options[:sslkey] || @environment.postgresql_file('postgresql.key'),
        sslmode: mode,
        sslrootcert: @options[:sslrootcert] || @environment.postgresql_file('root.crt'),
        sslsni: server_name_indication
      }
    end

    private

    # With the system's roots, anyone can get a certificate the server's
    # could be swapped for, so only verify-full is safe, as in libpq.
    def mode
      system_roots = @options[:sslrootcert] == SYSTEM_ROOTS
      mode = (@options[:sslmode] || (system_roots ? 'verify-full' : 'prefer')).to_s
      raise ArgumentError, "invalid sslmode value: #{mode.inspect}" unless MODES.include?(mode)
      return mode unless system_roots && mode != 'verify-full'

      raise ArgumentError, "weak sslmode #{mode.inspect} may not be used with sslrootcert=system (use \"verify-full\")"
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
