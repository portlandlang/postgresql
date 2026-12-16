# frozen_string_literal: true

RSpec.describe PostgreSQL::Encodings do
  subject(:encodings) { described_class.new }

  it 'maps UTF8 to UTF-8' do
    expect(encodings.ruby_encoding('UTF8')).to eq(Encoding::UTF_8)
  end

  it 'maps the LATIN encodings to their ISO 8859 parts' do
    expect(encodings.ruby_encoding('LATIN9')).to eq(Encoding::ISO_8859_15)
  end

  it 'maps the Windows code pages' do
    expect(encodings.ruby_encoding('WIN1252')).to eq(Encoding::Windows_1252)
  end

  it 'treats SQL_ASCII as binary, since the server does not check it' do
    expect(encodings.ruby_encoding('SQL_ASCII')).to eq(Encoding::BINARY)
  end

  it 'treats encodings Ruby does not have as binary' do
    expect(encodings.ruby_encoding('JOHAB')).to eq(Encoding::BINARY)
  end

  it 'treats unknown names as binary' do
    expect(encodings.ruby_encoding('KLINGON')).to eq(Encoding::BINARY)
  end
end
