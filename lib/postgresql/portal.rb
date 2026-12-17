# frozen_string_literal: true

module PostgreSQL
  # Runs the unnamed portal, once bound, a batch of rows at a time: Execute
  # with batch_size rows, then Flush, then the next batch when the server
  # says the portal's suspended. The caller sends Sync after.
  class Portal
    # encoding is the connection's client encoding, for text-format values.
    # types is a TypeRegistry to decode values with, or nil not to.
    def initialize(channel, batch_size:, encoding:, types: nil)
      @channel = channel
      @batch_size = batch_size
      @encoding = encoding
      @types = types
      @fields = []
      @row_decoder = nil
    end

    # Yields each row as a Hash by column name. Raises ServerError if the
    # server reports an error.
    def each_row
      execute
      until finished?(message = @channel.read_message)
        if message.is_a?(Protocol::Backend::DataRow)
          yield row(message.values)
        else
          handle(message)
        end
      end
    end

    private

    def execute
      @channel.write(Protocol::Frontend::Execute.new(max_rows: @batch_size), Protocol::Frontend::Flush.new)
    end

    def finished?(message)
      message.is_a?(Protocol::Backend::CommandComplete) || message.is_a?(Protocol::Backend::EmptyQueryResponse)
    end

    def handle(message)
      case message
      when Protocol::Backend::BindComplete, Protocol::Backend::NoData, Protocol::Backend::ParseComplete then nil
      when Protocol::Backend::ErrorResponse   then raise ServerError.for(message.fields)
      when Protocol::Backend::PortalSuspended then execute
      when Protocol::Backend::RowDescription  then describe(message.fields)
      else raise ProtocolError, "unexpected #{message.class.name} while fetching rows"
      end
    end

    def describe(fields)
      @fields = fields
      @row_decoder = RowDecoder.new(fields, @types, encoding: @encoding) if @types
    end

    # Text-format values are in the client encoding; binary-format values
    # stay binary. Then they're decoded, if types were given.
    def row(values)
      values = @fields.each_with_index.map do |field, index|
        field.format == :text ? values[index]&.force_encoding(@encoding) : values[index]
      end
      values = @row_decoder.decode(values) if @row_decoder
      @fields.map(&:name).zip(values).to_h
    end
  end
end
