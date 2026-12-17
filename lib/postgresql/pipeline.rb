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
    # PreparedStatement to run with them. result_format is :text, or
    # :binary for the server's binary format; anything else raises
    # ArgumentError, before anything's added.
    def query(sql, *params, result_format: :text)
      prepared = sql.is_a?(PreparedStatement)
      bind = Protocol::Frontend::Bind.new(statement: prepared ? sql.name : '',
                                          values: @outgoing.parameters(params),
                                          result_formats: [result_format])
      @messages.push(Protocol::Frontend::Parse.new(sql: @outgoing.convert(sql))) unless prepared
      @messages.push(bind, Protocol::Frontend::Describe.new(target: :portal), Protocol::Frontend::Execute.new)
      nil
    end
  end
end
