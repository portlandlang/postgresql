# frozen_string_literal: true

RSpec.describe PostgreSQL::ConnectionSettings do
  let(:environment) { { 'USER' => 'alice' } }

  def target_session_attrs(**) = described_class.new(environment:, **).target_session_attrs

  it 'accepts any session by default, like libpq' do
    expect(target_session_attrs).to eq('any')
  end

  it 'takes target_session_attrs' do
    expect(target_session_attrs(target_session_attrs: 'read-write')).to eq('read-write')
  end

  it 'reads PGTARGETSESSIONATTRS' do
    environment['PGTARGETSESSIONATTRS'] = 'standby'
    expect(target_session_attrs).to eq('standby')
  end

  it 'reads it from a URL' do
    expect(target_session_attrs(url: 'postgresql://one,two/shop?target_session_attrs=primary')).to eq('primary')
  end

  it 'rejects values libpq does' do
    expect { target_session_attrs(target_session_attrs: 'writable') }
      .to raise_error(ArgumentError, 'invalid target_session_attrs value: "writable"')
  end
end
