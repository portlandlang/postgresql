# frozen_string_literal: true

RSpec.describe PostgreSQL::Deadline do
  it 'has no time limit without seconds' do
    expect(described_class.new(nil).remaining).to be_nil
  end

  it 'counts down the seconds remaining' do
    expect(described_class.new(10).remaining).to be_between(9, 10)
  end

  it 'raises IO::TimeoutError once it has passed' do
    deadline = described_class.new(0.01)
    sleep 0.02

    expect { deadline.remaining }.to raise_error(IO::TimeoutError, 'timeout expired')
  end
end
