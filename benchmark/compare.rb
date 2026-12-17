# frozen_string_literal: true

# Compares this gem with pg on a ThrowawayServer. Run it with
# script/benchmark.

require 'pg'
require 'postgresql'
require_relative '../spec/support/throwaway_server'
require_relative 'connect_benchmarks'
require_relative 'decoding_benchmarks'
require_relative 'query_benchmarks'

server = ThrowawayServer.new.start
begin
  puts "pg #{PG::VERSION} (libpq #{PG.library_version}), postgresql #{PostgreSQL::VERSION}, #{RUBY_DESCRIPTION}"
  ConnectBenchmarks.new(server).run
  QueryBenchmarks.new(server).run
  DecodingBenchmarks.new(server).run
ensure
  server.stop
end
