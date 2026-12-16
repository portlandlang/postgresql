# frozen_string_literal: true

module PostgreSQL
  # A NOTIFY on a channel the connection LISTENs to: the channel, the
  # payload ("" if NOTIFY gave none), and the server process that sent it.
  Notification = Data.define(:channel, :payload, :process_id)
end
