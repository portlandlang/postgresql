# frozen_string_literal: true

module PostgreSQL
  # A connection service file, pg_service.conf, read as libpq reads it:
  # [name] starts a service's section, and each line after is a setting,
  # key=value. Lines starting with # are comments.
  class ServiceFile
    # The settings a service can have, by libpq's keyword, and the
    # ConnectionSettings option each is.
    KEYS = {
      'application_name' => :application_name,
      'channel_binding' => :channel_binding,
      'connect_timeout' => :connect_timeout,
      'dbname' => :database,
      'host' => :host,
      'max_protocol_version' => :max_protocol_version,
      'min_protocol_version' => :min_protocol_version,
      'passfile' => :passfile,
      'password' => :password,
      'port' => :port,
      'sslcert' => :sslcert,
      'sslkey' => :sslkey,
      'sslmode' => :sslmode,
      'sslnegotiation' => :sslnegotiation,
      'sslrootcert' => :sslrootcert,
      'sslsni' => :sslsni,
      'target_session_attrs' => :target_session_attrs,
      'user' => :user
    }.freeze

    def initialize(path)
      @path = path
    end

    # The settings of the service called name, as ConnectionSettings
    # options, or nil if the file doesn't define it, or doesn't exist.
    # Raises ArgumentError for a line that isn't a section or a setting, or a
    # setting not supported.
    def options_for(name)
      return unless File.file?(@path)

      sections[name]&.to_h { |line, number| setting(line, number) }
    end

    private

    # Each section's lines, with their line numbers, by the section's name.
    # The first section of a name is the one that counts.
    def sections
      sections = {}
      current = nil
      each_line do |line, number|
        if line.start_with?('[')
          current = new_section(sections, line)
        else
          current&.push([line, number])
        end
      end
      sections
    end

    # The lines array for the section header starts, kept in sections unless
    # a section of its name came before.
    def new_section(sections, header)
      name = header.delete_prefix('[').delete_suffix(']')
      sections.key?(name) ? [] : (sections[name] = [])
    end

    # Yields each line that isn't blank or a comment, stripped, and its
    # number.
    def each_line
      File.foreach(@path, chomp: true).with_index(1) do |line, number|
        line = line.strip
        yield line, number unless line.empty? || line.start_with?('#')
      end
    end

    # The ConnectionSettings option and value a key=value line sets.
    def setting(line, number)
      key, separator, value = line.partition('=')
      raise ArgumentError, "syntax error in service file \"#{@path}\", line #{number}" if separator.empty?

      option = KEYS.fetch(key.strip) do
        raise ArgumentError, "unsupported setting #{key.strip.inspect} in service file \"#{@path}\", line #{number}"
      end
      [option, value.strip]
    end
  end
end
