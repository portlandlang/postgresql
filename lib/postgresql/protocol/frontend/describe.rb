# frozen_string_literal: true

module PostgreSQL
  module Protocol
    module Frontend
      # Asks for a description of a prepared statement (its parameters and
      # columns) or a portal (its columns), named or unnamed ("").
      Describe = Data.define(:target, :name) do
        def initialize(target:, name: '') = super

        def encode = Writer.new.byte(TARGETS.fetch(target)).cstring(name).to_message('D')
      end
    end
  end
end
