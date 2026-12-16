# frozen_string_literal: true

module PostgreSQL
  # Prepares a password for SCRAM with SASLprep (RFC 4013), the way libpq
  # does: a password that isn't valid UTF-8, or that SASLprep prohibits, is
  # used as it is.
  #
  # SASLprep itself comes from the net-imap gem, which is only loaded for
  # passwords that aren't ASCII. An ASCII password is either unchanged by
  # SASLprep or prohibited by it, so it's always used as it is.
  class SASLprep
    # The password's bytes, prepared.
    def prepare(password)
      raw = password.b
      return raw if raw.ascii_only?

      utf8 = password.dup.force_encoding(Encoding::UTF_8)
      return raw unless utf8.valid_encoding?

      prepared = sasl_prep(utf8)
      prepared ? prepared.b : raw
    end

    private

    def sasl_prep(password)
      require 'net/imap'
      Net::IMAP::StringPrep::SASLprep.saslprep(password, exception: false)
    end
  end
end
