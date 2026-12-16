# frozen_string_literal: true

RSpec.describe PostgreSQL do
  it 'has a version number' do
    expect(PostgreSQL::VERSION).not_to be_nil
  end

  describe '.crypto' do
    around do |example|
      original = described_class.crypto
      example.run
    ensure
      described_class.crypto = original
    end

    it 'uses openssl by default' do
      expect(described_class.crypto).to be_a(PostgreSQL::OpenSSLCrypto)
    end

    it 'can be swapped for another backend' do
      backend = PostgreSQL::OpenSSLCrypto.new
      described_class.crypto = backend

      expect(described_class.crypto).to be(backend)
    end
  end

  describe '.connect', :server do
    it 'returns an open connection' do
      connection = described_class.connect(**server_options)

      expect(connection).to be_a(PostgreSQL::Connection).and have_attributes(closed?: false)
    ensure
      connection&.close
    end

    it 'accepts a URL' do
      connection = described_class.connect(server_url)

      expect(connection.transaction_status).to eq(:idle)
    ensure
      connection&.close
    end

    it 'yields the connection to a block, and closes it afterwards' do
      yielded = nil
      described_class.connect(**server_options) { yielded = it }

      expect(yielded).to be_closed
    end

    it 'returns what the block returns' do
      expect(described_class.connect(**server_options) { :result }).to eq(:result)
    end
  end
end
