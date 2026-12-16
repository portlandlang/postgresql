# frozen_string_literal: true

RSpec.describe PostgreSQL::Protocol::Frontend::Query do
  it 'encodes the same bytes psql sends' do
    message = described_class.new(sql: 'select 1 as one')

    expect(session_bytes('simple_query', :frontend)).to include(message.encode)
  end

  it 'encodes several statements as one query' do
    message = described_class.new(sql: 'select 1; select 2')

    expect(session_bytes('multiple_statements', :frontend)).to include(message.encode)
  end
end
