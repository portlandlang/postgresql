# frozen_string_literal: true

require 'socket'

module PostgreSQL
  # Opens the socket a Connection talks over, as its ConnectionSettings say.
  class SocketOpener
    attr_reader :settings

    def initialize(settings)
      @settings = settings
    end

    # timeout is the most seconds to wait for a TCP connection; nil waits
    # indefinitely. Past it, raises IO::TimeoutError. Unix sockets connect at
    # once or not at all.
    def open(timeout: nil)
      settings.unix_socket? ? unix : tcp(timeout)
    end

    private

    # libpq turns off Nagle's algorithm too, so small messages go out at once.
    def tcp(timeout)
      socket = TCPSocket.new(settings.host, settings.port, connect_timeout: timeout)
      socket.setsockopt(Socket::IPPROTO_TCP, Socket::TCP_NODELAY, 1)
      socket
    rescue SystemCallError, SocketError => error
      raise ConnectionError, "connection to #{settings.address} failed: #{error.message}"
    end

    def unix
      UNIXSocket.new(settings.socket_path)
    rescue SystemCallError, SocketError => error
      raise ConnectionError, "connection to #{settings.address} failed: #{error.message}"
    end
  end
end
