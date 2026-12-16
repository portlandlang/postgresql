# frozen_string_literal: true

module PostgreSQL
  # What Connection#copy_in yields: write COPY FROM STDIN's data to it with
  # <<. Writes needn't line up with rows. They're gathered into CopyData
  # messages of up to BUFFER_SIZE bytes.
  class CopyWriter
    BUFFER_SIZE = 65_536

    # outgoing converts text to the client encoding; nil leaves data as it
    # is, for the binary format.
    def initialize(channel, outgoing:)
      @channel = channel
      @outgoing = outgoing
      @buffer = ''.b
    end

    def <<(data)
      converted = @outgoing ? @outgoing.convert(data) : data
      @buffer << converted.b
      flush if @buffer.bytesize >= BUFFER_SIZE
      self
    end

    # Sends what's left, then CopyDone.
    def finish
      flush
      @channel.write(Protocol::Frontend::CopyDone.new)
    end

    private

    def flush
      return if @buffer.empty?

      @channel.write(Protocol::Frontend::CopyData.new(data: @buffer))
      @buffer = ''.b
    end
  end
end
