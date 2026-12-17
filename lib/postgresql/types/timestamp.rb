# frozen_string_literal: true

module PostgreSQL
  module Types
    # timestamp and timestamptz, as Time, from the ISO format of the server's
    # default DateStyle. As in pg, a timestamp without a time zone is taken
    # as local time, and one with keeps the server's offset. Anything else
    # (infinity, other DateStyles) stays a String.
    class Timestamp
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

      private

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
