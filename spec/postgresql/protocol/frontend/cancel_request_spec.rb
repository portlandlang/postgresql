# frozen_string_literal: true

RSpec.describe PostgreSQL::Protocol::Frontend::CancelRequest do
  # The BackendKeyData the server sent psql at startup.
  def backend_key_data
    File.open(session_path('cancel', :backend), 'rb') do |io|
      reader = PostgreSQL::Protocol::Reader.new(io)
      message = reader.read_message until message.is_a?(PostgreSQL::Protocol::Backend::BackendKeyData)
      message
    end
  end

  it 'encodes the same bytes psql sends to cancel a query' do
    key = backend_key_data
    request = described_class.new(process_id: key.process_id, secret_key: key.secret_key)

    expect(request.encode).to eq(session_bytes('cancel', :cancel_request))
  end
end
