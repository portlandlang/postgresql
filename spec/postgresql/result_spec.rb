# frozen_string_literal: true

RSpec.describe PostgreSQL::Result do
  subject(:result) do
    described_class.new(
      fields: [field('number'), field('name')],
      rows: [%w[1 one], ['2', nil]],
      command_tag: 'SELECT 2'
    )
  end

  def field(name)
    PostgreSQL::Protocol::Backend::FieldDescription.new(
      name:, table_oid: 0, column_number: 0, type_oid: 25, type_size: -1, type_modifier: -1, format: :text
    )
  end

  it 'names its columns' do
    expect(result.columns).to eq(%w[number name])
  end

  it 'has its rows as arrays of values' do
    expect(result.rows).to eq([%w[1 one], ['2', nil]])
  end

  it 'yields each row as a Hash by column name' do
    expect(result.to_a).to eq([{ 'number' => '1', 'name' => 'one' }, { 'number' => '2', 'name' => nil }])
  end

  it 'is Enumerable' do
    expect(result.map { it['number'] }).to eq(%w[1 2])
  end

  it 'counts its rows' do
    expect(result.size).to eq(2)
  end

  describe '#affected_rows' do
    it 'is the count at the end of the command tag' do
      expect(described_class.new(fields: [], rows: [], command_tag: 'INSERT 0 3').affected_rows).to eq(3)
    end

    it 'is nil for a command without a count' do
      expect(described_class.new(fields: [], rows: [], command_tag: 'CREATE TABLE').affected_rows).to be_nil
    end

    it 'is nil without a command tag' do
      expect(described_class.new(fields: [], rows: [], command_tag: nil).affected_rows).to be_nil
    end
  end
end
