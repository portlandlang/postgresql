# frozen_string_literal: true

RSpec.describe PostgreSQL::Protocol::Frontend::Sync do
  it 'encodes the same bytes psql sends after Execute' do
    expect(session_bytes('bind', :frontend)).to include(described_class.new.encode)
  end
end
