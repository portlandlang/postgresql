# frozen_string_literal: true

module PostgreSQL
  module Protocol
    module Frontend
      # The last message on a connection, sent before closing it.
      Terminate = Data.define do
        def encode = Writer.new.to_message('X')
      end
    end
  end
end
