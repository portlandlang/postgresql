# frozen_string_literal: true

require 'tmpdir'

RSpec.describe PostgreSQL::Connection, :server do
  describe 'with a password file' do
    let(:directory) { Dir.mktmpdir }
    let(:passfile) { File.join(directory, 'pgpass') }

    after { FileUtils.remove_entry(directory) }

    # A password file with line, readable by its owner only.
    def write_password_file(line)
      File.write(passfile, "#{line}\n")
      File.chmod(0o600, passfile)
    end

    def options = server_options(user: server.password_user, password: nil, passfile:)

    it 'logs in with the password from the file' do
      write_password_file("#{server.host}:#{server.port}:*:#{server.password_user}:#{server.password}")

      PostgreSQL.connect(**options) { expect(it.query('select current_user').rows).to eq([[server.password_user]]) }
    end

    it 'prefers a password given' do
      write_password_file("#{server.host}:#{server.port}:*:#{server.password_user}:wrong")

      PostgreSQL.connect(**options, password: server.password) { expect(it.closed?).to be(false) }
    end

    it 'fails as before when no line matches' do
      write_password_file("elsewhere:#{server.port}:*:#{server.password_user}:#{server.password}")

      expect { described_class.new(**options) }.to raise_error(PostgreSQL::ConnectionError, /no password supplied/)
    end
  end
end
