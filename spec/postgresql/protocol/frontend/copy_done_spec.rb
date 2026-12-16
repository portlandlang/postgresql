# frozen_string_literal: true

RSpec.describe PostgreSQL::Protocol::Frontend::CopyDone do
  it 'encodes the same bytes psql sends at the end of COPY FROM STDIN' do
    expect(session_bytes('copy_in', :frontend)).to include(described_class.new.encode)
  end
end
