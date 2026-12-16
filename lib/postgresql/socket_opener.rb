# frozen_string_literal: true

require 'socket'

module PostgreSQL
  # Opens the socket a Connection talks over, as its ConnectionSettings say.
  class SocketOpener
    attr_reader :settings

    def initialize(settings)
      @settings = settings
    end

    def open
      settings.unix_socket? ? unix : tcp
    end

    private

    # libpq turns off Nagle's algorithm too, so small messages go out at once.
    def tcp
      socket = TCPSocket.new(settings.host, settings.port)
      socket.setsockopt(Socket::IPPROTO_TCP, Socket::TCP_NODELAY, 1)
      socket
    rescue SystemCallError, SocketError => error
      raise ConnectionError, "connection to #{settings.host}:#{settings.port} failed: #{error.message}"
    end

    def unix
      UNIXSocket.new(settings.socket_path)
    rescue SystemCallError, SocketError => error
      raise ConnectionError, "connection to socket \"#{settings.socket_path}\" failed: #{error.message}"
    end
  end
end
