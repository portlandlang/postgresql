# frozen_string_literal: true

RSpec.describe PostgreSQL::Types::Array do
  def decode(text, element: nil, delimiter: ',') = described_class.new(element:, delimiter:).decode(text)

  it 'decodes an array of strings' do
    expect(decode('{a,b,c}')).to eq(%w[a b c])
  end

  it 'decodes each element with the element type' do
    expect(decode('{1,-2,3}', element: PostgreSQL::Types::Integer.new)).to eq([1, -2, 3])
  end

  it 'decodes an empty array' do
    expect(decode('{}')).to eq([])
  end

  it 'decodes NULL as nil, but not "NULL"' do
    expect(decode('{NULL,"NULL",null}')).to eq([nil, 'NULL', nil])
  end

  it 'decodes quoted elements, with their escapes' do
    expect(decode('{"a b","with \"quotes\"","back\\\\slash","{braces},comma",""}'))
      .to eq(['a b', 'with "quotes"', 'back\\slash', '{braces},comma', ''])
  end

  it 'decodes multidimensional arrays' do
    expect(decode('{{1,2},{3,4}}', element: PostgreSQL::Types::Integer.new)).to eq([[1, 2], [3, 4]])
  end

  it 'decodes arrays that start at another index' do
    expect(decode('[0:1]={7,8}', element: PostgreSQL::Types::Integer.new)).to eq([7, 8])
  end

  it 'takes the type delimiter, such as box\'s ;' do
    expect(decode('{(1,1),(0,0);(2,2),(1,1)}', delimiter: ';')).to eq(['(1,1),(0,0)', '(2,2),(1,1)'])
  end

  it 'keeps the encoding of multibyte text' do
    decoded = decode('{"größe ✓",日本}'.encode(Encoding::UTF_8))
    expect([decoded, decoded.map(&:encoding).uniq]).to eq([['größe ✓', '日本'], [Encoding::UTF_8]])
  end

  it 'rejects malformed arrays' do
    expect { decode('{1,2') }.to raise_error(PostgreSQL::ProtocolError, /malformed array/)
  end
end
