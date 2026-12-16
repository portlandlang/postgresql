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

    # Takes in each message before ReadyForQuery.
    def add(message)
      case message
      when Protocol::Backend::NoData, Protocol::Backend::ParseComplete then nil
      when Protocol::Backend::ErrorResponse        then @error = ServerError.for(message.fields)
      when Protocol::Backend::ParameterDescription then @parameter_types = message.type_oids
      when Protocol::Backend::RowDescription       then @fields = message.fields
      else raise ProtocolError, "unexpected #{message.class.name} in a statement description"
      end
    end

    # The PreparedStatement described. Raises the error if the server
    # reported one.
    def statement(name:, session:)
      raise @error if @error

      PreparedStatement.new(fields: @fields, name:, parameter_types: @parameter_types, session:)
    end
  end
end
