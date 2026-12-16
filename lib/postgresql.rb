# frozen_string_literal: true

require_relative 'postgresql/version'

module PostgreSQL
  class Error < StandardError; end

  # The server sent something that doesn't follow the protocol.
  class ProtocolError < Error; end
end

require_relative 'postgresql/connection_settings'
require_relative 'postgresql/protocol'
