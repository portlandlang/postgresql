# frozen_string_literal: true

require_relative 'postgresql/version'

module PostgreSQL
  class Error < StandardError; end
end

require_relative 'postgresql/protocol'
