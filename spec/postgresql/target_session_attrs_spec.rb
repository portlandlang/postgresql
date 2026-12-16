# frozen_string_literal: true

RSpec.describe PostgreSQL::TargetSessionAttrs do
  def parameters(in_hot_standby: 'off', default_transaction_read_only: 'off')
    { 'default_transaction_read_only' => default_transaction_read_only, 'in_hot_standby' => in_hot_standby }
  end

  let(:primary) { parameters }
  let(:read_only_primary) { parameters(default_transaction_read_only: 'on') }
  let(:standby) { parameters(in_hot_standby: 'on') }

  it 'accepts any session by default' do
    attrs = described_class.new(nil)
    expect([primary, standby].map { attrs.mismatch(it) }).to eq([nil, nil])
  end

  it 'wants a writable session for read-write' do
    attrs = described_class.new('read-write')
    expect([primary, read_only_primary, standby].map { attrs.mismatch(it) })
      .to eq([nil, 'session is read-only', 'session is read-only'])
  end

  it 'wants a read-only session for read-only' do
    attrs = described_class.new('read-only')
    expect([primary, read_only_primary, standby].map { attrs.mismatch(it) })
      .to eq(['session is not read-only', nil, nil])
  end

  it 'wants a server not in hot standby for primary' do
    attrs = described_class.new('primary')
    expect([read_only_primary, standby].map { attrs.mismatch(it) }).to eq([nil, 'server is in hot standby mode'])
  end

  it 'wants a server in hot standby for standby' do
    attrs = described_class.new('standby')
    expect([primary, standby].map { attrs.mismatch(it) }).to eq(['server is not in hot standby mode', nil])
  end

  it 'wants a standby first, then any server, for prefer-standby' do
    attrs = described_class.new('prefer-standby')
    expect(attrs.passes.map { [it.mismatch(primary), it.mismatch(standby)] })
      .to eq([['server is not in hot standby mode', nil], [nil, nil]])
  end

  it 'has one pass for the others' do
    expect(described_class.new('read-write').passes.map(&:value)).to eq(['read-write'])
  end

  it 'rejects other values, as libpq does' do
    expect { described_class.new('writable') }
      .to raise_error(ArgumentError, 'invalid target_session_attrs value: "writable"')
  end
end
