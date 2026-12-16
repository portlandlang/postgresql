# frozen_string_literal: true

module PostgreSQL
  # A password file, ~/.pgpass by default, read as libpq reads it. Each line
  # is host:port:database:user:password. Any of the first four can be *, to
  # match anything. \: is a colon and \\ a backslash. Lines starting with #
  # are comments.
  class PasswordFile
    def initialize(path)
      @path = path
    end

    # The password on the first line that matches, or nil. For a Unix
    # socket in one of the default directories, the host to match is
    # localhost, as in libpq. Like libpq, it ignores the file, with a
    # warning, unless it's a plain file only its owner can read.
    def password_for(host:, port:, database:, user:)
      return unless usable?

      wanted = [matched_host(host), port.to_s, database, user]
      File.foreach(@path, chomp: true) do |line|
        fields = fields(line.delete_suffix("\r"))
        next if line.start_with?('#') || fields.size < 5

        return unescape(fields.last) if matches?(fields.first(4), wanted)
      end
      nil
    end

    private

    def usable?
      return false unless File.exist?(@path)

      problem = self.problem
      warn "WARNING: password file \"#{@path}\" #{problem}" if problem
      problem.nil?
    end

    # What's wrong with the file, in libpq's words, if anything.
    def problem
      return 'is not a plain file' unless File.file?(@path)

      'has group or world access; permissions should be u=rw (0600) or less' if open_to_others?
    end

    def open_to_others? = File.stat(@path).mode.anybits?(0o077)

    def matched_host(host)
      ConnectionSettings::SOCKET_DIRECTORIES.include?(host) ? 'localhost' : host
    end

    def matches?(fields, wanted)
      fields.zip(wanted).all? { |field, value| field == '*' || unescape(field) == value }
    end

    # The line split at its first four unescaped colons, still escaped.
    def fields(line)
      fields = [+'']
      escaped = false
      line.each_char do |char|
        separator = char == ':' && !escaped && fields.size < 5
        separator ? fields << +'' : fields.last << char
        escaped = !escaped && char == '\\'
      end
      fields
    end

    def unescape(field)
      text = +''
      escaped = false
      field.each_char do |char|
        text << char if escaped || char != '\\'
        escaped = !escaped && char == '\\'
      end
      text
    end
  end
end
