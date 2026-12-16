# frozen_string_literal: true

module PostgreSQL
  module Protocol
    module Frontend
      # Closes a prepared statement or a portal, named or unnamed (""), so
      # the server can free it.
      Close = Data.define(:target, :name) do
        def initialize(target:, name: '') = super

        def encode = Writer.new.byte(TARGETS.fetch(target)).cstring(name).to_message('C')
      end
    end
  end
end
