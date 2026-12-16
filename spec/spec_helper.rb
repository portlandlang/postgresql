# frozen_string_literal: true

require 'postgresql'

require_relative 'support/server_helpers'
require_relative 'support/session_fixtures'
require_relative 'support/downgrading_server'
require_relative 'support/throwaway_server'
require_relative 'support/tls_recording_server'
require_relative 'support/tls_refusing_server'

RSpec.configure do |config|
  config.include SessionFixtures

  config.add_setting :throwaway_server
  config.include ServerHelpers, :server
  config.when_first_matching_example_defined(:server) do
    config.before(:suite) { config.throwaway_server = ThrowawayServer.new.start }
    config.after(:suite) { config.throwaway_server&.stop }
  end

  # Enable flags like --only-failures and --next-failure
  config.example_status_persistence_file_path = '.rspec_status'

  # Disable RSpec exposing methods globally on `Module` and `main`
  config.disable_monkey_patching!

  config.expect_with :rspec do |c|
    c.syntax = :expect
  end
end
