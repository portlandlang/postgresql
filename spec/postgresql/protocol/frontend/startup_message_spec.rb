# frozen_string_literal: true

RSpec.describe PostgreSQL::Protocol::Frontend::StartupMessage do
  subject(:message) do
    described_class.new(parameters: { user: 'postgres', database: 'postgres', application_name: 'psql' })
  end

  it 'encodes the same bytes psql sends' do
    expect(session_bytes('simple_query', :frontend)).to start_with(message.encode)
  end

  it 'asks for protocol 3.0 by default' do
    expect(message.protocol_version).to eq(196_608)
  end

  it 'encodes the same bytes psql sends for protocol 3.2' do
    message = described_class.new(parameters: { user: 'postgres', database: 'postgres', application_name: 'psql' },
                                  protocol_version: PostgreSQL::Protocol::VERSION_3_2)

    expect(session_bytes('protocol_3_2', :frontend)).to start_with(message.encode)
  end
end
