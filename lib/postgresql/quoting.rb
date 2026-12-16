# frozen_string_literal: true

module PostgreSQL
  # Quotes and escapes text to put into SQL, as libpq's PQescapeIdentifier,
  # PQescapeLiteral and PQescapeStringConn do. Bound parameters are better
  # for values; these are for what parameters can't stand in for, like
  # identifiers.
  class Quoting
    # encoding is the client encoding the text is converted to.
    # standard_conforming_strings is the server's setting: whether
    # backslashes in '…' are ordinary characters.
    def initialize(encoding:, standard_conforming_strings:)
      @encoding = encoding
      @standard_conforming_strings = standard_conforming_strings
    end

    # name in double quotes, with double quotes doubled. An Array is a
    # qualified name, its parts joined with dots.
    def quote_identifier(name)
      return name.map { quote_identifier(it) }.join('.') if name.is_a?(Array)

      %("#{checked(name).gsub('"', '""')}")
    end

    # text in single quotes, with single quotes doubled. As in libpq, text
    # with backslashes becomes an escape string, E'…', with them doubled,
    # and a space before it, so it reads the same whatever
    # standard_conforming_strings is.
    def quote_literal(text)
      text = checked(text).gsub("'", "''")
      return "'#{text}'" unless text.include?('\\')

      " E'#{double_backslashes(text)}'"
    end

    # text with single quotes doubled, to go between single quotes. With
    # standard_conforming_strings off, backslashes are doubled too.
    def escape_string(text)
      text = checked(text).gsub("'", "''")
      return text if @standard_conforming_strings

      double_backslashes(text)
    end

    private

    # text in the client encoding. Raises ArgumentError if it can't be
    # SQL text there.
    def checked(text)
      converted = convert(text.to_s)
      raise ArgumentError, "text has a zero byte: #{text.inspect}" if converted.include?("\0")

      converted
    end

    # With a binary client encoding (SQL_ASCII), the bytes go as they are.
    def convert(text)
      return text if @encoding == Encoding::BINARY

      converted = text.encode(@encoding)
      raise ArgumentError, "invalid #{@encoding} text: #{text.inspect}" unless converted.valid_encoding?

      converted
    rescue EncodingError => error
      raise ArgumentError, "invalid text for #{@encoding}: #{error.message}"
    end

    def double_backslashes(text) = text.gsub('\\') { '\\\\' }
  end
end
