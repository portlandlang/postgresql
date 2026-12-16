# frozen_string_literal: true

module PostgreSQL
  class Error < StandardError; end

  # Couldn't reach the server, or lost the connection to it.
  class ConnectionError < Error; end

  # Couldn't log in, for a reason found on this side: no password to give,
  # a server that failed to prove it knows the password, or channel binding
  # required but not possible. (A server that refuses the login raises a
  # ServerError, like InvalidPassword.)
  class AuthenticationError < ConnectionError; end

  # Couldn't start TLS: the server wouldn't when it was required, the
  # handshake failed, or the server's certificate didn't pass its checks.
  class SSLError < ConnectionError; end

  # The server sent something that doesn't follow the protocol.
  class ProtocolError < Error; end

  # The server reported an error. Each SQLSTATE has its own subclass (see
  # server_errors.rb), under the class for its first two characters: e.g.
  # DivisionByZero (22012) < DataException (22000) < ServerError.
  #
  # fields has everything the server sent, by name (see
  # Protocol::Backend::ErrorResponse).
  class ServerError < Error
    # The ServerError subclass for the fields' SQLSTATE: the exact one, else
    # the one for its class, else ServerError itself.
    def self.for(fields)
      code = fields[:code].to_s
      error_class = SERVER_ERRORS.fetch(code) { SERVER_ERRORS.fetch("#{code[0, 2]}000", self) }
      error_class.new(fields)
    end

    attr_reader :fields

    def initialize(fields)
      @fields = fields
      super(full_message_text)
    end

    # The SQLSTATE, e.g. "22012" for division by zero.
    def code = fields[:code]

    def detail = fields[:detail]

    def hint = fields[:hint]

    # ERROR, FATAL or PANIC.
    def severity = fields[:severity]

    private

    # The message, then DETAIL and HINT lines when there are any, as libpq
    # shows them.
    def full_message_text
      lines = [fields[:message]]
      lines << "DETAIL:  #{detail}" if detail
      lines << "HINT:  #{hint}" if hint
      lines.join("\n")
    end
  end
end
