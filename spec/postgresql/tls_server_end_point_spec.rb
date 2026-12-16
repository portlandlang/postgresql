# frozen_string_literal: true

require 'openssl'

# The expected hashes are the certificates' fingerprints, from the openssl
# command: openssl x509 -in <file> -noout -fingerprint -sha256 (or -sha384).
RSpec.describe PostgreSQL::TLSServerEndPoint do
  def certificate(name)
    path = File.expand_path("../fixtures/certificates/signed_with_#{name}.crt", __dir__)
    OpenSSL::X509::Certificate.new(File.read(path))
  end

  def hex(bytes) = bytes.unpack1('H*').upcase

  it 'hashes a certificate signed with SHA-256 with SHA-256' do
    expect(hex(described_class.new(certificate('sha256')).data))
      .to eq('2BFCE6AF544E9FA3165BD93066293E3AB9F37F9AB4388F6CD5C94CEC94F54059')
  end

  it 'hashes a certificate signed with SHA-384 with SHA-384' do
    expect(hex(described_class.new(certificate('sha384')).data))
      .to eq('81F40315B477338D51B905CFE216A902614FCE23C4C42402E54FB676F2CD3163667127' \
             '88F490BD93400AF83888FEAFAD')
  end

  it 'hashes a certificate signed with SHA-1 with SHA-256, as RFC 5929 says' do
    expect(hex(described_class.new(certificate('sha1')).data))
      .to eq('0710C9E272381220E96704F6C258A9055EB6794946E88E8D43C2E54E400157A4')
  end
end
