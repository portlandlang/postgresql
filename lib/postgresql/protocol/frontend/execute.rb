# frozen_string_literal: true

module PostgreSQL
  module Protocol
    module Frontend
      # Runs a portal, named or unnamed (""). With max_rows, it returns at
      # most that many rows, then PortalSuspended if there are more; 0 means
      # all of them.
      Execute = Data.define(:portal, :max_rows) do
        def initialize(portal: '', max_rows: 0) = super

        def encode = Writer.new.cstring(portal).int32(max_rows).to_message('E')
      end
    end
  end
end
