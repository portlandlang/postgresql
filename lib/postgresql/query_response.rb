# frozen_string_literal: true

module PostgreSQL
  # Collects the server's response to a query, which can hold several
  # statements: a Result for each, or the error that stopped them.
  class QueryResponse
    # encoding is the connection's client encoding, for text-format values.
    def initialize(encoding:)
      @encoding = encoding
      @results = []
      @fields = []
      @rows = []
      @error = nil
    end

    # Takes in each message before ReadyForQuery. ParseComplete,
    # BindComplete, NoData and the like carry nothing a Result needs.
    def add(message)
      case message
      when Protocol::Backend::BindComplete, Protocol::Backend::CloseComplete,
           Protocol::Backend::NoData, Protocol::Backend::ParseComplete then nil
      when Protocol::Backend::CommandComplete    then complete(message.tag)
      when Protocol::Backend::DataRow            then add_row(message.values)
      when Protocol::Backend::EmptyQueryResponse then complete(nil)
      when Protocol::Backend::ErrorResponse      then fail(message.fields)
      when Protocol::Backend::RowDescription     then @fields = message.fields
      else raise ProtocolError, "unexpected #{message.class.name} in a query response"
      end
    end

    def fail(fields)
      @error = ServerError.for(fields)
    end

    # The last statement's Result, like libpq's PQexec. Raises the error if
    # the server reported one.
    def result = results.last

    # Each statement's Result. Raises the error if the server reported one.
    def results
      raise @error if @error

      @results
    end

    private

    # Text-format values are in the client encoding; binary-format values
    # stay binary.
    def add_row(values)
      @rows << values.each_with_index.map do |value, index|
        @fields[index]&.format == :text ? value&.force_encoding(@encoding) : value
      end
    end

    def complete(command_tag)
      @results << Result.new(fields: @fields, rows: @rows, command_tag:)
      @fields = []
      @rows = []
    end
  end
end
