# frozen_string_literal: true

module PostgreSQL
  # libpq's target_session_attrs: the kind of session to accept, from the
  # in_hot_standby and default_transaction_read_only parameters the server
  # reports at startup.
  #
  # - any:            any session, the default
  # - read-write:     one that can write
  # - read-only:      one that can't
  # - primary:        on a server not in hot standby
  # - standby:        on a server in hot standby
  # - prefer-standby: on a server in hot standby if any, else any
  class TargetSessionAttrs
    VALUES = %w[any primary prefer-standby read-only read-write standby].freeze

    attr_reader :value

    def initialize(value)
      @value = value || 'any'
      return if VALUES.include?(@value)

      raise ArgumentError, "invalid target_session_attrs value: #{@value.inspect}"
    end

    # The rounds of servers to try, each with the TargetSessionAttrs a
    # server has to match: standby then any for prefer-standby, else just
    # this.
    def passes = value == 'prefer-standby' ? [self.class.new('standby'), self.class.new('any')] : [self]

    # Why a session with these ParameterStatus parameters doesn't match, in
    # libpq's words, or nil if it does.
    def mismatch(parameters)
      hot_standby = parameters['in_hot_standby'] == 'on'
      read_only = hot_standby || parameters['default_transaction_read_only'] == 'on'
      case value
      when 'primary', 'standby'      then hot_standby_mismatch(hot_standby)
      when 'read-only', 'read-write' then read_only_mismatch(read_only)
      end
    end

    private

    def hot_standby_mismatch(hot_standby)
      return if hot_standby == (value == 'standby')

      hot_standby ? 'server is in hot standby mode' : 'server is not in hot standby mode'
    end

    def read_only_mismatch(read_only)
      return if read_only == (value == 'read-only')

      read_only ? 'session is read-only' : 'session is not read-only'
    end
  end
end
