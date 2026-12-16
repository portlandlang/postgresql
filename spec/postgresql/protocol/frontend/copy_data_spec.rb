# frozen_string_literal: true

RSpec.describe PostgreSQL::Protocol::Frontend::CopyData do
  it 'encodes the same bytes psql sends for COPY FROM STDIN' do
    expect(session_bytes('copy_in', :frontend)).to include(described_class.new(data: "1\tone\n2\t\\N\n").encode)
  end
end
