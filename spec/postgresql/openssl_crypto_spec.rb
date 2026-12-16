# frozen_string_literal: true

RSpec.describe PostgreSQL::OpenSSLCrypto do
  subject(:crypto) { described_class.new }

  def hex(bytes) = bytes.unpack1('H*')

  it 'hashes with SHA-256 (FIPS 180-2, "abc")' do
    expect(hex(crypto.sha256('abc'))).to eq('ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad')
  end

  it 'computes HMAC-SHA-256 (RFC 4231, test case 2)' do
    expect(hex(crypto.hmac_sha256(key: 'Jefe', data: 'what do ya want for nothing?')))
      .to eq('5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843')
  end

  it 'derives a key with PBKDF2-HMAC-SHA-256 (RFC 7914, section 11)' do
    key = crypto.pbkdf2_hmac_sha256(password: 'passwd', salt: 'salt', iterations: 1)

    expect(hex(key)).to eq('55ac046e56e3089fec1691c22544b605f94185216dde0465e68b9d57c20dacbc')
  end

  it 'hashes with MD5 (RFC 1321, "abc")' do
    expect(hex(crypto.md5('abc'))).to eq('900150983cd24fb0d6963f7d28e17f72')
  end

  it 'returns binary strings' do
    expect(crypto.sha256('abc').encoding).to eq(Encoding::BINARY)
  end

  it 'compares equal strings as equal' do
    expect(crypto.secure_compare('signature', 'signature')).to be(true)
  end

  it 'compares different strings as different, whatever their lengths' do
    expect([crypto.secure_compare('signature', 'signaturf'), crypto.secure_compare('sign', 'signature')])
      .to eq([false, false])
  end
end
