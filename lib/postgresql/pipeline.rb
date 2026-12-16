# frozen_string_literal: true

module PostgreSQL
  # Queries to send to the server together, as extended query messages,
  # ahead of one Sync. See Connection#pipeline.
  class Pipeline
    # The messages for the queries so far.
    attr_reader :messages

    # outgoing is an OutgoingText for the client encoding.
    def initialize(outgoing)
      @outgoing = outgoing
      @messages = []
    end

    # Adds a query: sql, one statement with $1, $2, … for params, or a
    # PreparedStatement to run with them.
    def query(sql, *params)
      statement = sql.is_a?(PreparedStatement) ? sql.name : parse(sql)
      @messages.push(Protocol::Frontend::Bind.new(statement:, values: @outgoing.parameters(params)),
                     Protocol::Frontend::Describe.new(target: :portal),
                     Protocol::Frontend::Execute.new)
      nil
    end

    private

    # Adds a Parse for sql as the unnamed statement, and returns its name.
    def parse(sql)
      @messages.push(Protocol::Frontend::Parse.new(sql: @outgoing.convert(sql)))
      ''
    end
  end
end
