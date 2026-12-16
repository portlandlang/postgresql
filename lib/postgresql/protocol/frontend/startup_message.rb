# frozen_string_literal: true

module PostgreSQL
  module Protocol
    module Frontend
      # The first message on a connection: the protocol version, then the
      # connection parameters (user, database, application_name, …).
      StartupMessage = Data.define(:parameters, :protocol_version) do
        def initialize(parameters:, protocol_version: VERSION_3_0) = super

        def encode
          writer = Writer.new.int32(protocol_version)
          parameters.each { |name, value| writer.cstring(name).cstring(value) }
          writer.byte("\0").to_message
        end
      end
    end
  end
end
