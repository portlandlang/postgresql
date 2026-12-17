# frozen_string_literal: true

require_relative 'types/array'
require_relative 'types/array_parser'
require_relative 'types/binary_array_parser'
require_relative 'types/boolean'
require_relative 'types/bytea'
require_relative 'types/date'
require_relative 'types/float'
require_relative 'types/integer'
require_relative 'types/json'
require_relative 'types/jsonb'
require_relative 'types/numeric'
require_relative 'types/oid'
require_relative 'types/text'
require_relative 'types/timestamp'
require_relative 'types/timestamp_with_time_zone'
require_relative 'types/uuid'
require_relative 'types/built_in'

module PostgreSQL
  # Decoders for values, for Connection's opt-in decode_types: each has
  # decode(text), for the server's text format, and decode_binary(data), for
  # its binary format.
  module Types
  end
end
