# frozen_string_literal: true

require 'openssl'

module PostgreSQL
  # The cryptography password authentication needs, from Ruby's openssl.
  # This is the default; see PostgreSQL.crypto to use another.
  #
  # Another backend needs the same methods. They take and return binary
  # strings.
  class OpenSSLCrypto
    SHA256_LENGTH = 32

    def hmac_sha256(key:, data:) = OpenSSL::HMAC.digest('SHA256', key, data)

    # Only MD5 password authentication uses it, which PostgreSQL 18
    # deprecates.
    def md5(data) = OpenSSL::Digest.digest('MD5', data)

    # A key as long as a SHA-256 digest, which is what SCRAM-SHA-256 needs.
    def pbkdf2_hmac_sha256(password:, salt:, iterations:)
      OpenSSL::KDF.pbkdf2_hmac(password, salt:, iterations:, length: SHA256_LENGTH, hash: 'SHA256')
    end

    # Whether the strings are equal, in time that doesn't depend on where they
    # differ.
    def secure_compare(expected, actual)
      return false unless expected.bytesize == actual.bytesize

      OpenSSL.fixed_length_secure_compare(expected, actual)
    end

    def sha256(data) = OpenSSL::Digest.digest('SHA256', data)
  end
end
