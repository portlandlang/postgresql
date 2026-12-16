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

    # See Connection#prepare.
    def prepare(sql)
      name = next_statement_name
      write(Protocol::Frontend::Parse.new(name:, sql: outgoing_text(sql)),
            Protocol::Frontend::Describe.new(target: :statement, name:),
            Protocol::Frontend::Sync.new)
      description = StatementDescription.new
      read_until_ready { description_message(it, description) }
      description.statement(name:, session: self)
    end

    # See Connection#query.
    def query(sql, params)
      if params.empty?
        write(Protocol::Frontend::Query.new(sql: outgoing_text(sql)))
      else
        write(Protocol::Frontend::Parse.new(sql: outgoing_text(sql)), *run_messages('', params))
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

    def description_message(message, description)
      case message
      when Protocol::Backend::NoData, Protocol::Backend::ParseComplete then nil
      when Protocol::Backend::ErrorResponse        then description.fail(message.fields)
      when Protocol::Backend::ParameterDescription then description.parameters(message.type_oids)
      when Protocol::Backend::RowDescription       then description.describe(message.fields)
      else raise ProtocolError, "unexpected #{message.class.name} in a statement description"
      end
    end

    # A name for a new prepared statement, unique to this session.
    def next_statement_name
      @statement_count += 1
      "postgresql_ruby_#{@statement_count}"
    end

    # The messages that run the statement named statement, once, with
    # params, through the unnamed portal.
    def run_messages(statement, params)
      [Protocol::Frontend::Bind.new(statement:, values: parameter_values(params)),
       Protocol::Frontend::Describe.new(target: :portal),
       Protocol::Frontend::Execute.new,
       Protocol::Frontend::Sync.new]
    end

    def write(*messages)
      raise ConnectionError, 'connection is closed' if @channel.closed?

      @channel.write(*messages)
    end

    # Text for each parameter, in the client encoding, or nil for NULL.
    def parameter_values(params)
      params.map do |param|
        case param
        when nil    then nil
        when String then outgoing_text(param)
        else outgoing_text(param.to_s)
        end
      end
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

    # Text converted to the client encoding. With a binary client encoding
    # (SQL_ASCII), the bytes go as they are.
    def outgoing_text(text)
      return text if encoding == Encoding::BINARY

      text.encode(encoding)
    end
  end
end
