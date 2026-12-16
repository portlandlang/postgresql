# frozen_string_literal: true

module PostgreSQL
  # Converts what's sent to the server, queries and parameters, to the
  # client encoding. With a binary client encoding (SQL_ASCII), the bytes go
  # as they are.
  class OutgoingText
    def initialize(encoding)
      @encoding = encoding
    end

    def convert(text)
      return text if @encoding == Encoding::BINARY

      text.encode(@encoding)
    end

    # Text for each parameter, or nil for NULL. Strings go as they are, and
    # anything else as its to_s.
    def parameters(params)
      params.map do |param|
        case param
        when nil    then nil
        when String then convert(param)
        else convert(param.to_s)
        end
      end
    end
  end
end
