# frozen_string_literal: true

require 'socket'

RSpec.describe ThrowawayServer do
  subject(:server) { described_class.new }

  after { server.stop }

  it 'accepts TCP connections once started' do
    server.start

    expect { TCPSocket.new(server.host, server.port).close }.not_to raise_error
  end

  it 'refuses TCP connections once stopped' do
    server.start
    server.stop

    expect { TCPSocket.new(server.host, server.port) }.to raise_error(Errno::ECONNREFUSED)
  end

  it 'removes its directory once stopped' do
    server.start
    directory = server.directory
    server.stop

    expect(File.exist?(directory)).to be(false)
  end
end
