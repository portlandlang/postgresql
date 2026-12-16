# frozen_string_literal: true

RSpec.describe PostgreSQL::ServerError do
  def error(**fields) = described_class.for({ severity: 'ERROR', message: 'went wrong', **fields })

  describe '.for' do
    it "picks the class for the error's SQLSTATE" do
      expect(error(code: '22012')).to be_a(PostgreSQL::DivisionByZero)
    end

    it 'nests each class under its SQLSTATE class' do
      expect(error(code: '22012')).to be_a(PostgreSQL::DataException).and be_a(described_class)
    end

    it 'falls back to the SQLSTATE class for an unknown code within it' do
      expect(error(code: '22ZZZ').class).to eq(PostgreSQL::DataException)
    end

    it 'falls back to ServerError for an unknown class' do
      expect(error(code: 'ZZ999').class).to eq(described_class)
    end
  end

  it "has the server's message" do
    expect(error(code: '22012').message).to eq('went wrong')
  end

  it 'adds the detail and the hint, when there are any' do
    expect(error(code: '22012', detail: 'Some detail.', hint: 'Some hint.').message)
      .to eq("went wrong\nDETAIL:  Some detail.\nHINT:  Some hint.")
  end

  it 'exposes the common fields' do
    expect(error(code: '22012', detail: 'Some detail.', hint: 'Some hint.'))
      .to have_attributes(code: '22012', severity: 'ERROR', detail: 'Some detail.', hint: 'Some hint.')
  end
end
