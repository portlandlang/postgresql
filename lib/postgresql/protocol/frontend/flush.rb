# frozen_string_literal: true

module PostgreSQL
  module Protocol
    module Frontend
      # Asks the server to send what it has for the extended query messages
      # so far, without ending them as Sync does.
      Flush = Data.define do
        def encode = Writer.new.to_message('H')
      end
    end
  end
end
