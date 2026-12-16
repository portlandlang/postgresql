# frozen_string_literal: true

module PostgreSQL
  # A point in time to give up by, a number of seconds from when it's made.
  # Without seconds there's no limit.
  class Deadline
    def initialize(seconds)
      @expires_at = (now + seconds if seconds)
    end

    # Seconds left, or nil for no limit. Raises IO::TimeoutError once the
    # deadline has passed.
    def remaining
      return if @expires_at.nil?

      seconds = @expires_at - now
      raise IO::TimeoutError, 'timeout expired' unless seconds.positive?

      seconds
    end

    private

    def now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
  end
end
