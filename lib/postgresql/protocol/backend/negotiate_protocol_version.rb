# frozen_string_literal: true

module PostgreSQL
  module Protocol
    module Backend
      # The server doesn't support the protocol version asked for, or some
      # of the _pq_ options. newest_version is the newest it does support,
      # encoded as in StartupMessage; it carries on with that.
      NegotiateProtocolVersion = Data.define(:newest_version, :unrecognized_options)
    end
  end
end
