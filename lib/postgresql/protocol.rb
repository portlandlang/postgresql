# frozen_string_literal: true

module PostgreSQL
  # PostgreSQL's frontend/backend protocol, version 3: the messages a client
  # sends (Frontend) and receives (Backend), named as in PostgreSQL's "Message
  # Formats" documentation.
  module Protocol
    # Protocol version numbers, as sent in StartupMessage: major in the high
    # 16 bits, minor in the low 16.
    VERSION_3_0 = (3 << 16) | 0
  end
end

require_relative 'protocol/writer'
require_relative 'protocol/frontend/query'
require_relative 'protocol/frontend/startup_message'
require_relative 'protocol/frontend/terminate'
