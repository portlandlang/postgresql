# frozen_string_literal: true

RSpec.describe PostgreSQL::Protocol::Frontend::Terminate do
  it 'encodes the same bytes psql sends last' do
    expect(session_bytes('simple_query', :frontend)).to end_with(described_class.new.encode)
  end
end
