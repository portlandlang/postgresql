# frozen_string_literal: true

RSpec.describe PostgreSQL::Protocol::Frontend::Execute do
  it 'encodes the same bytes psql sends to run the unnamed portal to the end' do
    expect(session_bytes('bind', :frontend)).to include(described_class.new.encode)
  end

  it 'encodes a most number of rows to return' do
    expect(described_class.new(max_rows: 100).encode).to eq("E\0\0\0\x09\0\0\0\0\x64".b)
  end
end
