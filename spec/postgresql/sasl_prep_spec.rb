# frozen_string_literal: true

RSpec.describe PostgreSQL::SASLprep do
  subject(:sasl_prep) { described_class.new }

  it 'leaves an ASCII password as it is' do
    expect(sasl_prep.prepare('pencil')).to eq('pencil')
  end

  it 'normalizes with NFKC (RFC 4013, example 4)' do
    expect(sasl_prep.prepare("\u{2168}")).to eq('IX')
  end

  it 'removes characters that are commonly mapped to nothing (RFC 4013, example 1)' do
    expect(sasl_prep.prepare("I\u{00AD}X")).to eq('IX')
  end

  it 'maps non-ASCII spaces to spaces' do
    expect(sasl_prep.prepare("pass\u{00A0}word")).to eq('pass word')
  end

  it 'uses a password with prohibited characters as it is, like libpq' do
    expect(sasl_prep.prepare("pass\u{FFFD}word")).to eq("pass\u{FFFD}word".b)
  end

  it 'uses a password that is not UTF-8 as it is, like libpq' do
    expect(sasl_prep.prepare("pass\xFFword".b)).to eq("pass\xFFword".b)
  end

  it 'returns binary strings' do
    expect(sasl_prep.prepare("\u{2168}").encoding).to eq(Encoding::BINARY)
  end
end
