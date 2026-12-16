# frozen_string_literal: true

module PostgreSQL
  module Protocol
    module Backend
      # A prepared statement's parameter types, as OIDs, in answer to
      # Describe.
      ParameterDescription = Data.define(:type_oids)
    end
  end
end
