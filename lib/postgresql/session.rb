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
    end

    # See Connection#query.
    def query(sql, params)
      if params.empty?
        @channel.write(Protocol::Frontend::Query.new(sql: outgoing_text(sql)))
      else
        @channel.write(*extended_query(sql, params))
      end
      read_response
    end

    private

    def encoding = @channel.encoding

    # The messages that run sql once with params, through the unnamed
    # statement and portal.
    def extended_query(sql, params)
      [Protocol::Frontend::Parse.new(sql: outgoing_text(sql)),
       Protocol::Frontend::Bind.new(values: parameter_values(params)),
       Protocol::Frontend::Describe.new(target: :portal),
       Protocol::Frontend::Execute.new,
       Protocol::Frontend::Sync.new]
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

    # The messages after ParseComplete, BindComplete, NoData and the like
    # carry nothing a Result needs.
    def query_message(message, response)
      case message
      when Protocol::Backend::BindComplete, Protocol::Backend::NoData, Protocol::Backend::ParseComplete then nil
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
      until (message = @channel.read_message).is_a?(Protocol::Backend::ReadyForQuery)
        query_message(message, response)
      end
      @transaction_status = message.transaction_status
      response.result
    end

    # Text converted to the client encoding. With a binary client encoding
    # (SQL_ASCII), the bytes go as they are.
    def outgoing_text(text)
      return text if encoding == Encoding::BINARY

      text.encode(encoding)
    end
  end
end
