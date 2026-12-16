# frozen_string_literal: true

module PostgreSQL
  module Protocol
    module Backend
      # The portal returned as many rows as Execute asked for, and has more.
      # It's in place of CommandComplete.
      PortalSuspended = Data.define
    end
  end
end
