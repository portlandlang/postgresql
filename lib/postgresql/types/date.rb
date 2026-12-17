# frozen_string_literal: true

module PostgreSQL
  module Types
    # date, as Date, from the ISO format (YYYY-MM-DD) of the server's default
    # DateStyle. As in pg, anything else (infinity, BC dates, years past 9999,
    # other DateStyles) stays a String. date is loaded when one's first
    # needed.
    class Date
      FORMAT = /\A(?<year>\d{4})-(?<month>\d\d)-(?<day>\d\d)\z/

      def initialize
        require 'date'
      end

      def decode(text)
        match = FORMAT.match(text)
        return text unless match

        ::Date.new(Integer(match[:year], 10), Integer(match[:month], 10), Integer(match[:day], 10), ::Date::GREGORIAN)
      end
    end
  end
end
