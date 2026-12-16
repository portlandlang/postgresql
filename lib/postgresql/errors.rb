# frozen_string_literal: true

module PostgreSQL
  class Error < StandardError; end

  # Couldn't reach the server, or lost the connection to it.
  class ConnectionError < Error; end

  # The server sent something that doesn't follow the protocol.
  class ProtocolError < Error; end

  # The server reported an error. fields has everything the server sent, by
  # name (see Protocol::Backend::ErrorResponse).
  class ServerError < Error
    attr_reader :fields

    def initialize(fields)
      @fields = fields
      super(fields[:message])
    end

    # The SQLSTATE, e.g. "3D000" for a database that doesn't exist.
    def code = fields[:code]
  end
end
