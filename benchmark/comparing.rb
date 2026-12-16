# frozen_string_literal: true

require 'benchmark/ips'

# Runs a comparison between pg and this gem, each a report, and prints it.
module Comparing
  private

  def compare(title)
    puts "\n== #{title}"
    Benchmark.ips do |benchmark|
      benchmark.config(time: 3, warmup: 1)
      yield benchmark
      benchmark.compare!
    end
  end
end
