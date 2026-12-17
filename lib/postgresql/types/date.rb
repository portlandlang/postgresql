# frozen_string_literal: true

module PostgreSQL
  module Types
    # date, as Date, from the ISO format (YYYY-MM-DD) of the server's default
    # DateStyle. As in pg, anything else (infinity, BC dates, years past 9999,
    # other DateStyles) stays a String. date is loaded when one's first
    # needed.
    #
    # In binary, it's 4 bytes: days since 2000-01-01, with the largest and
    # smallest values for infinity and -infinity, which stay Strings.
    class Date
      FORMAT = /\A(?<year>\d{4})-(?<month>\d\d)-(?<day>\d\d)\z/
      JULIAN_DAY_2000 = 2_451_545
      SPECIAL_DAYS = { -(2**31) => '-infinity', (2**31) - 1 => 'infinity' }.freeze

      def initialize
        require 'date'
      end

      def decode(text)
        match = FORMAT.match(text)
        return text unless match

        ::Date.new(Integer(match[:year], 10), Integer(match[:month], 10), Integer(match[:day], 10), ::Date::GREGORIAN)
      end

      def decode_binary(data)
        days = data.unpack1('l>')
        SPECIAL_DAYS.fetch(days) { ::Date.jd(JULIAN_DAY_2000 + days, ::Date::GREGORIAN) }
      end
    end
  end
end
