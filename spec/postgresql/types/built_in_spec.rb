# frozen_string_literal: true

RSpec.describe PostgreSQL::Types::BuiltIn, :server do
  def catalog(sql, oids) = PostgreSQL.connect(**server_options) { it.query(sql, "{#{oids.join(',')}}").rows.to_h }

  it 'has the right OIDs for the built-in types it decodes' do
    names = catalog('select oid::text, typname::text from pg_type where oid = any($1::oid[])',
                    described_class::TYPES.keys)
    expect(names.transform_keys(&:to_i)).to eq(described_class::TYPES)
  end

  it 'has the right element types for the built-in arrays it decodes' do
    elements = catalog('select oid::text, typelem::text from pg_type where oid = any($1::oid[])',
                       described_class::ARRAYS.keys)
    expect(elements.to_h { |oid, element| [oid.to_i, element.to_i] }).to eq(described_class::ARRAYS)
  end

  it 'has a decoder for each type' do
    expect(described_class::TYPES.values - described_class::DECODERS.keys).to be_empty
  end
end
