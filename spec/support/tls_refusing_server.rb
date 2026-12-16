# frozen_string_literal: true

require 'socket'

# A stand-in for a server without TLS, for one connection: it answers the
# SSLRequest with "N", reads the message that follows (a StartupMessage, if
# the client carries on), then hangs up.
class TLSRefusingServer
  attr_reader :port

  # The bytes that followed the SSLRequest, or nil if none did.
  attr_reader :received

  def initialize
    @listener = TCPServer.new('127.0.0.1', 0)
    @port = @listener.addr[1]
    @thread = Thread.new { serve }
  end

  # Waits for the connection to end, then stops listening.
  def stop
    @thread.join(5)
    @listener.close
    self
  end

  private

  def serve
    client = @listener.accept
    client.read(8)
    client.write('N')
    length = client.read(4)
    @received = length && (length + client.read(length.unpack1('l>') - 4))
  ensure
    client&.close
  end
end
