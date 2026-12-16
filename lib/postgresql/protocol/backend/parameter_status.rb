# frozen_string_literal: true

module PostgreSQL
  module Protocol
    module Backend
      # The current value of a server setting, such as client_encoding or
      # TimeZone. Sent at startup, and again whenever a reported setting changes.
      ParameterStatus = Data.define(:name, :value)
    end
  end
end
