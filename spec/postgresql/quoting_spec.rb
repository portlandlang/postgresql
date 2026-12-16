# frozen_string_literal: true

RSpec.describe PostgreSQL::Quoting do
  subject(:quoting) { described_class.new(encoding: Encoding::UTF_8, standard_conforming_strings: true) }

  describe '#quote_identifier' do
    it 'wraps a name in double quotes' do
      expect(quoting.quote_identifier('things')).to eq('"things"')
    end

    it 'doubles double quotes' do
      expect(quoting.quote_identifier('say "hi"')).to eq('"say ""hi"""')
    end

    it 'joins the parts of a qualified name with dots' do
      expect(quoting.quote_identifier(%w[public things])).to eq('"public"."things"')
    end
  end

  describe '#quote_literal' do
    it 'wraps text in single quotes' do
      expect(quoting.quote_literal('hello')).to eq("'hello'")
    end

    it 'doubles single quotes' do
      expect(quoting.quote_literal("it's")).to eq("'it''s'")
    end

    it 'doubles backslashes and makes an escape string, like libpq' do
      expect(quoting.quote_literal('a\\b')).to eq(" E'a\\\\b'")
    end
  end

  describe '#escape_string' do
    it 'doubles single quotes, without adding any' do
      expect(quoting.escape_string("it's")).to eq("it''s")
    end

    it 'leaves backslashes with standard_conforming_strings on' do
      expect(quoting.escape_string('a\\b')).to eq('a\\b')
    end

    it 'doubles backslashes with standard_conforming_strings off' do
      quoting = described_class.new(encoding: Encoding::UTF_8, standard_conforming_strings: false)

      expect(quoting.escape_string('a\\b')).to eq('a\\\\b')
    end
  end

  it 'converts to the client encoding' do
    quoting = described_class.new(encoding: Encoding::ISO_8859_1, standard_conforming_strings: true)

    expect(quoting.quote_literal('café')).to eq("'café'".encode(Encoding::ISO_8859_1))
  end

  it 'rejects text with a zero byte, which SQL text cannot hold' do
    expect { quoting.quote_literal("a\0b") }.to raise_error(ArgumentError, 'text has a zero byte: "a\u0000b"')
  end

  it 'rejects text that is not valid in its encoding' do
    expect { quoting.quote_identifier("\xFF".dup.force_encoding(Encoding::UTF_8)) }
      .to raise_error(ArgumentError, /invalid/)
  end
end
