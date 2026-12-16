# frozen_string_literal: true

RSpec.describe PostgreSQL::Protocol::Reader do
  def read_until_ready(session)
    File.open(session_path(session, :backend), 'rb') do |io|
      reader = described_class.new(io)
      messages = [reader.read_message]
      messages << reader.read_message until messages.last.is_a?(PostgreSQL::Protocol::Backend::ReadyForQuery)
      messages
    end
  end

  def read_messages(path, count:)
    File.open(path, 'rb') do |io|
      reader = described_class.new(io)
      Array.new(count) { reader.read_message }
    end
  end

  def message_fixture(name) = File.expand_path("../../fixtures/messages/#{name}.bin", __dir__)

  describe 'a startup' do
    subject(:messages) { read_until_ready('simple_query') }

    it 'starts with AuthenticationOk' do
      expect(messages.first).to eq(PostgreSQL::Protocol::Backend::AuthenticationOk.new)
    end

    it 'reports server parameters' do
      expect(messages).to include(
        PostgreSQL::Protocol::Backend::ParameterStatus.new(name: 'client_encoding', value: 'UTF8'),
        PostgreSQL::Protocol::Backend::ParameterStatus.new(name: 'TimeZone', value: 'UTC')
      )
    end

    it 'sends the backend key for cancel requests' do
      keys = messages.grep(PostgreSQL::Protocol::Backend::BackendKeyData)

      expect(keys).to match(
        [have_attributes(process_id: an_instance_of(Integer), secret_key: have_attributes(bytesize: 4))]
      )
    end

    it 'ends ready for a query, outside a transaction' do
      expect(messages.last).to eq(PostgreSQL::Protocol::Backend::ReadyForQuery.new(transaction_status: :idle))
    end
  end

  it 'reads a protocol 3.2 startup, with a longer backend key' do
    keys = read_until_ready('protocol_3_2').grep(PostgreSQL::Protocol::Backend::BackendKeyData)

    expect(keys).to match([have_attributes(secret_key: have_attributes(bytesize: 32))])
  end

  # Recorded from a PostgreSQL 18 server asked for protocol 3.3, with an
  # option it doesn't know.
  it 'reads NegotiateProtocolVersion: the newest version, and the options not recognized' do
    expect(read_messages(message_fixture('negotiate_protocol_version'), count: 1)).to eq(
      [PostgreSQL::Protocol::Backend::NegotiateProtocolVersion.new(
        newest_version: PostgreSQL::Protocol::VERSION_3_2,
        unrecognized_options: ['_pq_.unknown_option']
      )]
    )
  end

  it 'returns nil at the end of the stream' do
    expect(read_messages(File::NULL, count: 1)).to eq([nil])
  end

  it 'raises on a message type it does not know' do
    expect { read_messages(message_fixture('unknown_type'), count: 1) }
      .to raise_error(PostgreSQL::ProtocolError, /unknown message type "~"/)
  end

  it 'raises when the stream ends in the middle of a message' do
    expect { read_messages(message_fixture('truncated'), count: 2) }
      .to raise_error(PostgreSQL::ProtocolError, /ended in the middle of a message/)
  end

  describe '#wait' do
    let(:sockets) { UNIXSocket.pair }
    let(:reader) { described_class.new(sockets.first) }

    # The server's last message in the notification session: a
    # ReadyForQuery.
    let(:ready_for_query) { session_bytes('notification', :backend).byteslice(-6, 6) }

    after { sockets.each(&:close) }

    it 'returns false when nothing arrives in time' do
      expect(reader.wait(0.01)).to be(false)
    end

    it 'returns true once a message arrives' do
      sockets.last.write(ready_for_query)

      expect(reader.wait(1)).to be(true)
    end

    it 'leaves the message whole for read_message' do
      sockets.last.write(ready_for_query)
      reader.wait(1)

      expect(reader.read_message).to eq(PostgreSQL::Protocol::Backend::ReadyForQuery.new(transaction_status: :idle))
    end

    it 'returns true at the end of the stream, where read_message returns nil' do
      sockets.last.close

      expect([reader.wait(1), reader.read_message]).to eq([true, nil])
    end

    it 'counts what was already read into a buffer' do
      sockets.last.write(ready_for_query * 2)
      reader.read_message

      expect(reader.wait(0)).to be(true)
    end
  end
end
