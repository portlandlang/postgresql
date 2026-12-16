# frozen_string_literal: true

RSpec.describe PostgreSQL::Protocol::Frontend::Flush do
  it 'encodes the same bytes psql sends for \flushrequest' do
    expect(session_bytes('flush', :frontend)).to include(described_class.new.encode)
  end
end
