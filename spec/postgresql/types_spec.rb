# frozen_string_literal: true

RSpec.describe PostgreSQL::Types do
  describe PostgreSQL::Types::Boolean do
    it 'decodes t and f' do
      expect(%w[t f].map { described_class.new.decode(it) }).to eq([true, false])
    end
  end

  describe PostgreSQL::Types::Integer do
    it 'decodes integers of any size' do
      expect(%w[0 -32768 9223372036854775807].map { described_class.new.decode(it) })
        .to eq([0, -32_768, 9_223_372_036_854_775_807])
    end
  end

  describe PostgreSQL::Types::Float do
    it 'decodes floats' do
      expect(%w[1.5 -0.25 1e+100].map { described_class.new.decode(it) }).to eq([1.5, -0.25, 1e100])
    end

    it 'decodes the special values, as pg does' do
      decoded = %w[Infinity -Infinity NaN].map { described_class.new.decode(it) }
      expect([decoded[0], decoded[1], decoded[2].nan?]).to eq([Float::INFINITY, -Float::INFINITY, true])
    end
  end

  describe PostgreSQL::Types::Numeric do
    it 'decodes numerics as BigDecimal, keeping every digit' do
      value = described_class.new.decode('12345678901234567890.123456789')
      expect([value.class, value.to_s('F')]).to eq([BigDecimal, '12345678901234567890.123456789'])
    end

    it 'decodes the special values' do
      decoded = %w[Infinity -Infinity NaN].map { described_class.new.decode(it) }
      expect(decoded.map(&:to_s)).to eq(%w[Infinity -Infinity NaN])
    end
  end

  describe PostgreSQL::Types::Bytea do
    it 'decodes the hex format to binary' do
      value = described_class.new.decode('\x00ff4869')
      expect([value, value.encoding]).to eq(["\x00\xFFHi".b, Encoding::BINARY])
    end

    it 'decodes the escape format to binary' do
      expect(described_class.new.decode('Hi\\\\\000\377')).to eq("Hi\\\x00\xFF".b)
    end
  end

  describe PostgreSQL::Types::Date do
    it 'decodes ISO dates as Date' do
      expect(described_class.new.decode('2026-12-16')).to eq(Date.new(2026, 12, 16))
    end

    it 'leaves other dates as strings, as pg does' do
      expect(['infinity', '-infinity', '0044-03-15 BC'].map { described_class.new.decode(it) })
        .to eq(['infinity', '-infinity', '0044-03-15 BC'])
    end
  end

  describe PostgreSQL::Types::Timestamp do
    def decode(text) = described_class.new.decode(text)

    it 'decodes timestamps without a time zone as local time, as pg does' do
      expect(decode('2026-12-16 09:41:07')).to eq(Time.new(2026, 12, 16, 9, 41, 7))
    end

    it 'keeps fractions of a second' do
      expect(decode('2026-12-16 09:41:07.123456').subsec).to eq(Rational(123_456, 1_000_000))
    end

    it 'keeps the offset a timestamp with a time zone has' do
      time = decode('2026-12-16 09:41:07.5+05:30')
      expect([time.utc_offset, time.utc]).to eq([19_800, Time.utc(2026, 12, 16, 4, 11, 7.5)])
    end

    it 'takes offsets in hours, minutes and seconds' do
      expect(%w[-08 +05:30 -00:01:15].map { decode("2026-12-16 09:41:07#{it}").utc_offset })
        .to eq([-28_800, 19_800, -75])
    end

    it 'decodes BC years' do
      expect(decode('0044-03-15 12:00:00+00 BC').year).to eq(-43)
    end

    it 'leaves the special values as strings, as pg does' do
      expect(%w[infinity -infinity].map { decode(it) }).to eq(%w[infinity -infinity])
    end
  end

  describe PostgreSQL::Types::JSON do
    it 'parses JSON' do
      expect(described_class.new.decode('{"tags": ["a", "b"], "count": 2, "note": null}'))
        .to eq({ 'tags' => %w[a b], 'count' => 2, 'note' => nil })
    end

    it 'parses scalars' do
      expect(['"text"', '42', 'true', 'null'].map { described_class.new.decode(it) }).to eq(['text', 42, true, nil])
    end
  end
end
