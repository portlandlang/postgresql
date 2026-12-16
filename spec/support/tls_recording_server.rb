# frozen_string_literal: true

require 'openssl'
require 'socket'

# A stand-in server for one connection that agrees to TLS, records what the
# client says in its TLS handshake, then hangs up. It takes TLS either way:
# after an SSLRequest, or straight away (direct TLS).
class TLSRecordingServer
  # The first byte of a TLS handshake record, which a direct TLS connection
  # starts with.
  HANDSHAKE_RECORD = "\x16".b

  # The ALPN protocols the client offered.
  attr_reader :alpn_protocols

  attr_reader :port

  # The host name the client sent with SNI, or nil if it sent none.
  attr_reader :server_name

  # Serves with certificates (Certificates)'s server certificate. With
  # alpn: false, it picks no ALPN protocol, like a server that doesn't know
  # ALPN.
  def initialize(certificates, alpn: true)
    @context = context(certificates, alpn:)
    @listener = TCPServer.new('127.0.0.1', 0)
    @port = @listener.addr[1]
    @thread = Thread.new { serve }
  end

  # Whether the client started TLS straight away, without an SSLRequest.
  def direct? = @direct

  # Waits for the connection to end, then stops listening.
  def stop
    @thread.join(5)
    @listener.close
    self
  end

  private

  def context(certificates, alpn:)
    context = OpenSSL::SSL::SSLContext.new
    context.cert = OpenSSL::X509::Certificate.new(File.read(certificates.server_certificate_path))
    context.key = OpenSSL::PKey.read(File.read(certificates.server_key_path))
    context.servername_cb = method(:record_server_name)
    context.alpn_select_cb = method(:record_alpn_protocols) if alpn
    context
  end

  # Picks the first, like a server that knows them all.
  def record_alpn_protocols(protocols)
    @alpn_protocols = protocols
    protocols.first
  end

  # Returning nil keeps the context.
  def record_server_name((_socket, name))
    @server_name = name
    nil
  end

  def serve
    client = @listener.accept
    @direct = client.recv(1, Socket::MSG_PEEK) == HANDSHAKE_RECORD
    agree_to_ssl_request(client) unless @direct
    tls = OpenSSL::SSL::SSLSocket.new(client, @context)
    tls.accept
    tls.close
  rescue OpenSSL::SSL::SSLError, IOError, SystemCallError
    # The client gave up on the handshake; what it sent is recorded.
  ensure
    client&.close
  end

  def agree_to_ssl_request(client)
    client.read(8)
    client.write('S')
  end
end
