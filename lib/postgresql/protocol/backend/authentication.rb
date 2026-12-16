# frozen_string_literal: true

module PostgreSQL
  module Protocol
    module Backend
      # Included by every Authentication* message (type R), so they can be
      # handled together.
      module Authentication
      end
    end
  end
end
