# frozen_string_literal: true

module PostgreSQL
  # Collects the server's response to preparing a statement and describing
  # it: its parameter types and columns, or the error that stopped it.
  class StatementDescription
    def initialize
      @error = nil
      @fields = []
      @parameter_types = []
    end

    def describe(fields)
      @fields = fields
    end

    def fail(fields)
      @error = ServerError.for(fields)
    end

    def parameters(type_oids)
      @parameter_types = type_oids
    end

    # The PreparedStatement described. Raises the error if the server
    # reported one.
    def statement(name:, session:)
      raise @error if @error

      PreparedStatement.new(fields: @fields, name:, parameter_types: @parameter_types, session:)
    end
  end
end
