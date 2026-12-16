# frozen_string_literal: true

require 'socket'

# A stand-in for a server, or a pooler, that only knows protocol 3.0, for one
# connection: it answers the StartupMessage with NegotiateProtocolVersion,
# then with the startup a real server sent psql, from the simple_query
# session, up to its first ReadyForQuery. It hangs up once the client does.
class DowngradingServer
  include SessionFixtures

  attr_reader :port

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
    length = client.read(4)
    client.read(length.unpack1('l>') - 4)
    client.write(negotiate_protocol_version + startup)
    client.read
  rescue IOError, SystemCallError
    nil
  ensure
    client&.close
  end

  def negotiate_protocol_version
    PostgreSQL::Protocol::Writer.new.int32(PostgreSQL::Protocol::VERSION_3_0).int32(0).to_message('v')
  end

  # The recorded startup, through its ReadyForQuery ("Z", length 5, status).
  def startup
    backend = session_bytes('simple_query', :backend)
    backend.byteslice(0, backend.index("Z\x00\x00\x00\x05".b) + 6)
  end
end
