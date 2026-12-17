# frozen_string_literal: true

module PostgreSQL
  module Types
    # timestamp and timestamptz, as Time, from the ISO format of the server's
    # default DateStyle. As in pg, a timestamp without a time zone is taken
    # as local time, and one with keeps the server's offset. Anything else
    # (infinity, other DateStyles) stays a String.
    #
    # In binary, it's 8 bytes: microseconds since 2000-01-01 00:00:00, with
    # the largest and smallest values for infinity and -infinity, which stay
    # Strings. For a timestamp, that's its wall-clock time, taken as local
    # time, as in text. See TimestampWithTimeZone for timestamptz.
    class Timestamp
      EPOCH_2000 = 946_684_800
      SPECIAL_MICROSECONDS = { -(2**63) => '-infinity', (2**63) - 1 => 'infinity' }.freeze
      FORMAT = /
        \A(?<year>\d{4,})-(?<month>\d\d)-(?<day>\d\d)
        \ (?<hour>\d\d):(?<minute>\d\d):(?<second>\d\d)(?<fraction>\.\d+)?
        (?:(?<offset_sign>[+-])(?<offset_hours>\d\d)(?::(?<offset_minutes>\d\d))?(?::(?<offset_seconds>\d\d))?)?
        (?<bc>\ BC)?\z
      /x

      def decode(text)
        match = FORMAT.match(text)
        return text unless match

        parts = [year(match), *match.values_at(:month, :day, :hour, :minute).map { Integer(it, 10) }, seconds(match)]
        return Time.new(*parts) unless match[:offset_sign]

        Time.new(*parts, offset(match))
      end

      def decode_binary(data)
        microseconds = data.unpack1('q>')
        SPECIAL_MICROSECONDS.fetch(microseconds) do
          time = utc(microseconds)
          Time.new(time.year, time.month, time.day, time.hour, time.min, time.sec + time.subsec)
        end
      end

      private

      # The Time microseconds after 2000-01-01, in UTC.
      def utc(microseconds) = Time.at(EPOCH_2000, microseconds, :usec, in: 'UTC')

      # 1 BC is year 0, 2 BC is -1, and so on.
      def year(match)
        year = Integer(match[:year], 10)
        match[:bc] ? 1 - year : year
      end

      def seconds(match)
        seconds = Integer(match[:second], 10)
        match[:fraction] ? seconds + Rational("0#{match[:fraction]}") : seconds
      end

      # The offset from UTC, in seconds.
      def offset(match)
        seconds = (Integer(match[:offset_hours], 10) * 3600) +
                  (Integer(match[:offset_minutes] || '0', 10) * 60) +
                  Integer(match[:offset_seconds] || '0', 10)
        match[:offset_sign] == '-' ? -seconds : seconds
      end
    end
  end
end
