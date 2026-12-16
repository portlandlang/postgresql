# frozen_string_literal: true

module PostgreSQL
  # Collects the server's response to one simple query, which can hold
  # several statements: a Result for each, or the error that stopped them.
  class QueryResponse
    def initialize
      @results = []
      @fields = []
      @rows = []
      @error = nil
    end

    def add_row(values)
      @rows << values
    end

    def complete(command_tag)
      @results << Result.new(fields: @fields, rows: @rows, command_tag:)
      @fields = []
      @rows = []
    end

    def describe(fields)
      @fields = fields
    end

    def empty
      complete(nil)
    end

    def fail(fields)
      @error = ServerError.for(fields)
    end

    # The last statement's Result, like libpq's PQexec. Raises the error if
    # the server reported one.
    def result
      raise @error if @error

      @results.last
    end
  end
end
