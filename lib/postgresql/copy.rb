# frozen_string_literal: true

module PostgreSQL
  # Handles the COPY messages in a query's response. COPY FROM STDIN calls
  # input with a CopyWriter; COPY TO STDOUT calls output with each row.
  # Without input, COPY FROM STDIN is refused, with CopyFail; without
  # output, COPY TO STDOUT's rows are dropped.
  class Copy
    REFUSAL = 'COPY FROM STDIN needs Connection#copy_in'

    # encoding is the connection's client encoding, for text-format rows;
    # outgoing converts text to it.
    def initialize(channel, encoding:, outgoing:, input: nil, output: nil)
      @channel = channel
      @encoding = encoding
      @outgoing = outgoing
      @input = input
      @output = output
      @input_error = nil
      @output_format = :text
    end

    # Handles a message that handles? says is a COPY message.
    def handle(message)
      case message
      when Protocol::Backend::CopyData        then @output&.call(output_text(message.data))
      when Protocol::Backend::CopyDone        then nil
      when Protocol::Backend::CopyInResponse  then copy_in(message.format)
      when Protocol::Backend::CopyOutResponse then @output_format = message.format
      end
    end

    # Whether message is a COPY message.
    def handles?(message)
      message.is_a?(Protocol::Backend::CopyData) || message.is_a?(Protocol::Backend::CopyDone) ||
        message.is_a?(Protocol::Backend::CopyInResponse) || message.is_a?(Protocol::Backend::CopyOutResponse)
    end

    # Raises what input raised, if it raised anything. The server's answer
    # to the CopyFail sent for it has been read by then.
    def raise_input_error
      raise @input_error if @input_error
    end

    private

    # Runs input, then sends CopyDone. If input raises, or leaves early, it
    # sends CopyFail instead, so the server rolls the COPY back.
    def copy_in(format)
      return @channel.write(Protocol::Frontend::CopyFail.new(message: REFUSAL)) unless @input

      finished = false
      begin
        write_input(format)
        finished = true
      rescue StandardError => error
        @input_error = error
      ensure
        @channel.write(Protocol::Frontend::CopyFail.new(message: failure)) unless finished
      end
    end

    def write_input(format)
      writer = CopyWriter.new(@channel, outgoing: (@outgoing if format == :text))
      @input.call(writer)
      writer.finish
    end

    # Why the COPY was abandoned, in ASCII, which every client encoding
    # takes.
    def failure
      return 'COPY abandoned' unless @input_error

      "#{@input_error.class}: #{@input_error.message}".encode(Encoding::US_ASCII, invalid: :replace, undef: :replace)
    end

    # Text-format rows are in the client encoding; binary data stays binary.
    def output_text(data) = @output_format == :text ? data.force_encoding(@encoding) : data
  end
end
