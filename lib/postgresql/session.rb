# frozen_string_literal: true

module PostgreSQL
  # The conversation with the server once startup is done: sends queries
  # over the Channel and reads what comes back.
  class Session
    # :idle, :in_transaction or :failed, as of the last ReadyForQuery.
    attr_reader :transaction_status

    def initialize(channel, transaction_status:)
      @channel = channel
      @transaction_status = transaction_status
      @statement_count = 0
    end

    # Frees the prepared statement named name.
    def close_statement(name)
      write(Protocol::Frontend::Close.new(target: :statement, name:), Protocol::Frontend::Sync.new)
      read_response
      nil
    end

    # See Connection#each_row. Runs sql, or the prepared statement named
    # statement if there's no sql.
    def each_row(params, batch_size:, sql: nil, statement: '', &)
      raise ArgumentError, "batch_size must be 1 or more, not #{batch_size}" unless batch_size.positive?

      parse = Protocol::Frontend::Parse.new(sql: outgoing.convert(sql)) if sql
      write(*parse,
            Protocol::Frontend::Bind.new(statement:, values: outgoing.parameters(params)),
            Protocol::Frontend::Describe.new(target: :portal))
      fetch(batch_size, &)
    end

    # See Connection#prepare.
    def prepare(sql)
      name = next_statement_name
      write(Protocol::Frontend::Parse.new(name:, sql: outgoing.convert(sql)),
            Protocol::Frontend::Describe.new(target: :statement, name:),
            Protocol::Frontend::Sync.new)
      description = StatementDescription.new
      read_until_ready { description.add(it) }
      description.statement(name:, session: self)
    end

    # See Connection#query.
    def query(sql, params)
      if params.empty?
        write(Protocol::Frontend::Query.new(sql: outgoing.convert(sql)))
      else
        write(Protocol::Frontend::Parse.new(sql: outgoing.convert(sql)), *run_messages('', params))
      end
      read_response
    end

    # Runs the prepared statement named name with params.
    def query_prepared(name, params)
      write(*run_messages(name, params))
      read_response
    end

    private

    def encoding = @channel.encoding

    # Runs the bound portal a batch at a time, yielding each row. Syncs
    # however it ends, even by an error or the block leaving early, so the
    # connection's ready for more.
    def fetch(batch_size, &)
      Portal.new(@channel, batch_size:, encoding:).each_row(&)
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

    # The messages that run the statement named statement, once, with
    # params, through the unnamed portal.
    def run_messages(statement, params)
      [Protocol::Frontend::Bind.new(statement:, values: outgoing.parameters(params)),
       Protocol::Frontend::Describe.new(target: :portal),
       Protocol::Frontend::Execute.new,
       Protocol::Frontend::Sync.new]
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

    # ParseComplete, BindComplete, NoData and the like carry nothing a Result
    # needs.
    def query_message(message, response)
      case message
      when Protocol::Backend::BindComplete, Protocol::Backend::CloseComplete,
           Protocol::Backend::NoData, Protocol::Backend::ParseComplete then nil
      when Protocol::Backend::CommandComplete    then response.complete(message.tag)
      when Protocol::Backend::DataRow            then response.add_row(message.values)
      when Protocol::Backend::EmptyQueryResponse then response.empty
      when Protocol::Backend::ErrorResponse      then response.fail(message.fields)
      when Protocol::Backend::RowDescription     then response.describe(message.fields)
      else raise ProtocolError, "unexpected #{message.class.name} in a query response"
      end
    end

    # The Result of the messages up to ReadyForQuery, or the error the server
    # reported.
    def read_response
      response = QueryResponse.new(encoding:)
      read_until_ready { query_message(it, response) }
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
