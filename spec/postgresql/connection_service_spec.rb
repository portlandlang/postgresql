# frozen_string_literal: true

require 'tmpdir'

RSpec.describe PostgreSQL::Connection, :server do
  describe 'with a service' do
    let(:directory) { Dir.mktmpdir }
    let(:servicefile) { File.join(directory, 'pg_service.conf') }

    before do
      File.write(servicefile, <<~SERVICES)
        [throwaway]
        host=#{server.host}
        port=#{server.port}
        dbname=#{server.database}
        user=#{server.password_user}
        password=#{server.password}
      SERVICES
    end

    after { FileUtils.remove_entry(directory) }

    it "connects with the service's settings" do
      PostgreSQL.connect(service: 'throwaway', servicefile:, sslmode: 'disable') do |connection|
        expect(connection.query('select current_user').rows).to eq([[server.password_user]])
      end
    end
  end
end
