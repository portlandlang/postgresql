# frozen_string_literal: true

RSpec.describe PostgreSQL do
  it 'has a version number' do
    expect(PostgreSQL::VERSION).not_to be_nil
  end
end
