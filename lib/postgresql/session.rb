# frozen_string_literal: true

module PostgreSQL
  # The conversation with the server once startup is done: sends queries
  # over the Channel and reads what comes back.
  class Session
    # :idle, :in_transaction or :failed, as of the last ReadyForQuery.
    attr_reader :transaction_status

    # With decode_types, values in results are decoded with a TypeRegistry.
    def initialize(channel, transaction_status:, decode_types: false)
      @channel = channel
      @transaction_status = transaction_status
      @statement_count = 0
      @types = TypeRegistry.new(self) if decode_types
    end

    # Frees the prepared statement named name.
    def close_statement(name)
      write(Protocol::Frontend::Close.new(target: :statement, name:), Protocol::Frontend::Sync.new)
      read_response
      nil
    end

    # See Connection#copy_in.
    def copy_in(sql, &input) = copy(sql, Copy.new(@channel, encoding:, outgoing:, input:))

    # See Connection#copy_out.
    def copy_out(sql, &output) = copy(sql, Copy.new(@channel, encoding:, outgoing:, output:))

    # See Connection#each_row. Runs sql, or the prepared statement named
    # statement if there's no sql.
    def each_row(params, batch_size:, result_format: :text, sql: nil, statement: '', &)
      raise ArgumentError, "batch_size must be 1 or more, not #{batch_size}" unless batch_size.positive?

      values = outgoing.parameters(params)
      bind = Protocol::Frontend::Bind.new(statement:, values:, result_formats: [result_format])
      parse = Protocol::Frontend::Parse.new(sql: outgoing.convert(sql)) if sql
      write(*parse, bind, Protocol::Frontend::Describe.new(target: :portal))
      fetch(batch_size, &)
    end

    # See Connection#pipeline.
    def pipeline
      pipeline = Pipeline.new(outgoing)
      yield pipeline
      return [] if pipeline.messages.empty?

      write(*pipeline.messages, Protocol::Frontend::Sync.new)
      response = QueryResponse.new(encoding:)
      read_until_ready { response.add(it) }
      response.results.map { decoded(it) }
    end

    # See Connection#prepare.
    def prepare(sql)
      name = next_statement_name
      write(Protocol::Frontend::Parse.new(name:, sql: outgoing.convert(sql)),
            Protocol::Frontend::Describe.new(target: :statement, name:),
            Protocol::Frontend::Sync.new)
      description = StatementDescription.new
      read_until_ready { description.add(it) }
      description.statement(name:, session: self).tap { @types&.look_up(it.fields.map(&:type_oid)) }
    end

    # See Connection#query. sql can also be a PreparedStatement.
    def query(sql, params, result_format: :text)
      if params.empty? && sql.is_a?(String) && result_format == :text
        write(Protocol::Frontend::Query.new(sql: outgoing.convert(sql)))
      else
        pipeline = Pipeline.new(outgoing)
        pipeline.query(sql, *params, result_format:)
        write(*pipeline.messages, Protocol::Frontend::Sync.new)
      end
      decoded(read_response)
    end

    private

    # result with its values decoded, when decoding types.
    def decoded(result) = @types && result ? @types.decode(result, encoding:) : result

    def encoding = @channel.encoding

    # Runs sql as a simple query, with copy handling its COPY. Reads up to
    # ReadyForQuery however it ends, even by an error or a block leaving
    # early, so the connection's ready for more.
    def copy(sql, copy)
      write(Protocol::Frontend::Query.new(sql: outgoing.convert(sql)))
      response = QueryResponse.new(encoding:)
      read_copy_response(copy, response)
      copy.raise_input_error
      response.result
    end

    def read_copy_response(copy, response)
      finished = false
      read_until_ready { copy.handles?(it) ? copy.handle(it) : response.add(it) }
      finished = true
    ensure
      read_until_ready { nil } unless finished || @channel.closed?
    end

    # Runs the bound portal a batch at a time, yielding each row. Syncs
    # however it ends, even by an error or the block leaving early, so the
    # connection's ready for more.
    def fetch(batch_size, &)
      Portal.new(@channel, batch_size:, encoding:, types: @types).each_row(&)
    ensure
      sync unless @channel.closed?
    end

    # Converts queries and parameters to the client encoding, as it is now.
    def outgoing = OutgoingText.new(encoding)

    # A name for a new prepared statement, unique to this session.
    def next_statement_name
      @statement_count += 1
      "postgresql_ruby_#{@statement_count}"
    end

    # Ends the extended query messages and reads up to ReadyForQuery,
    # skipping whatever's left of the portal's rows. Raises an error the
    # server reports there.
    def sync
      write(Protocol::Frontend::Sync.new)
      response = QueryResponse.new(encoding:)
      read_until_ready { response.fail(it.fields) if it.is_a?(Protocol::Backend::ErrorResponse) }
      response.result
    end

    def write(*messages)
      raise ConnectionError, 'connection is closed' if @channel.closed?

      @channel.write(*messages)
    end

    # The Result of the messages up to ReadyForQuery, or the error the server
    # reported.
    def read_response
      copy = Copy.new(@channel, encoding:, outgoing:)
      response = QueryResponse.new(encoding:)
      read_until_ready { copy.handles?(it) ? copy.handle(it) : response.add(it) }
      response.result
    end

    # Yields each message up to ReadyForQuery, then notes the transaction
    # status.
    def read_until_ready
      until (message = @channel.read_message).is_a?(Protocol::Backend::ReadyForQuery)
        yield message
      end
      @transaction_status = message.transaction_status
    end
  end
end
