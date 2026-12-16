# frozen_string_literal: true

module PostgreSQL
  module Protocol
    module Backend
      # A warning or informational message from the server. It can arrive at
      # any time. fields is shaped like ErrorResponse's.
      NoticeResponse = Data.define(:fields)
    end
  end
end
