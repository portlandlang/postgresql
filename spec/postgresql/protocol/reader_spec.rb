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
end
