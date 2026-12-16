# frozen_string_literal: true

RSpec.describe PostgreSQL::Notice do
  subject(:notice) do
    described_class.new(
      fields: { severity: 'WARNING', code: '01000', message: 'careful', detail: 'Some detail.', hint: 'Some hint.' }
    )
  end

  it 'exposes the common fields' do
    expect(notice).to have_attributes(
      severity: 'WARNING', code: '01000', message: 'careful', detail: 'Some detail.', hint: 'Some hint.'
    )
  end

  it 'reads like libpq shows it' do
    expect(notice.to_s).to eq('WARNING:  careful')
  end
end
