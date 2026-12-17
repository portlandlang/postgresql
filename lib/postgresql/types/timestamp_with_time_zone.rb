# frozen_string_literal: true

module PostgreSQL
  module Types
    # timestamptz: in text, like Timestamp. In binary, its microseconds are
    # from 2000-01-01 00:00:00 UTC, with no offset, so it's that moment in
    # local time, as in pg.
    class TimestampWithTimeZone < Timestamp
      def decode_binary(data)
        microseconds = data.unpack1('q>')
        SPECIAL_MICROSECONDS.fetch(microseconds) { utc(microseconds).localtime }
      end
    end
  end
end
