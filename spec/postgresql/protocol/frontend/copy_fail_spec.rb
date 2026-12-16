# frozen_string_literal: true

# psql only sends CopyFail when reading its input fails, so there's no
# recorded session of it. Connection#copy_in's specs check the server takes
# it.
RSpec.describe PostgreSQL::Protocol::Frontend::CopyFail do
  it 'encodes "f", the length, then the message, null-terminated' do
    expect(described_class.new(message: 'oops').encode).to eq("f\x00\x00\x00\x09oops\x00".b)
  end
end
