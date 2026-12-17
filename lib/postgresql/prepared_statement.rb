# frozen_string_literal: true

module PostgreSQL
  # A statement prepared on the server by Connection#prepare, to run as
  # many times as needed with different parameters. Close it when done.
  class PreparedStatement
    # Protocol::Backend::FieldDescription for each column it returns.
    attr_reader :fields

    # Its name on the server.
    attr_reader :name

    # The type OID of each parameter, as the server inferred them.
    attr_reader :parameter_types

    def initialize(fields:, name:, parameter_types:, session:)
      @fields = fields
      @name = name
      @parameter_types = parameter_types
      @session = session
    end

    # Frees it on the server. It can't run after.
    def close = @session.close_statement(name)

    def columns = fields.map(&:name)

    # Runs it with params, like Connection#each_row.
    def each_row(*params, batch_size: 1000, result_format: :text, &)
      return enum_for(:each_row, *params, batch_size:, result_format:) unless block_given?

      @session.each_row(params, batch_size:, result_format:, statement: name, &)
    end

    # Runs it with params, like Connection#query, and returns a Result.
    def query(*params, result_format: :text) = @session.query(self, params, result_format:)
  end
end
