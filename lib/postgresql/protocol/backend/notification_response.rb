# frozen_string_literal: true

module PostgreSQL
  module Protocol
    module Backend
      # A NOTIFY on a channel the session LISTENs to, from the server process
      # process_id. It can arrive at any time.
      NotificationResponse = Data.define(:process_id, :channel, :payload)
    end
  end
end
