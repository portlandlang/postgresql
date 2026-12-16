# frozen_string_literal: true

require 'tmpdir'

RSpec.describe PostgreSQL::PasswordFile do
  let(:directory) { Dir.mktmpdir }

  after { FileUtils.remove_entry(directory) }

  # A copy of the fixture with mode, since git only keeps the executable bit.
  def password_file(mode: 0o600)
    path = File.join(directory, 'pgpass')
    FileUtils.cp(File.expand_path('../fixtures/pgpass/pgpass', __dir__), path)
    File.chmod(mode, path)
    described_class.new(path)
  end

  def password(host: 'db.example.com', port: 5432, database: 'shop', user: 'alice', **)
    password_file(**).password_for(host:, port:, database:, user:)
  end

  # What the block returns, with what it writes to stderr thrown away.
  def without_warnings
    original = $stderr
    $stderr = File.open(File::NULL, 'w')
    yield
  ensure
    $stderr.close
    $stderr = original
  end

  it 'finds the password on the first line that matches' do
    expect(password).to eq('alice-shop')
  end

  it 'matches * to anything' do
    expect(password(database: 'warehouse')).to eq('alice-anywhere')
  end

  it 'unescapes \\: and \\\\' do
    expect(password(user: 'bob')).to eq('bob:colon\\backslash')
  end

  it 'takes the rest of the line as the password, colons and all' do
    expect(password(user: 'dave')).to eq('colons:in:the:password')
  end

  it 'returns nil when no line matches' do
    expect(password(user: 'erin')).to be_nil
  end

  it 'matches localhost for a socket in a default directory, like libpq' do
    expect(password(host: '/tmp', user: 'carol')).to eq('carol-local')
  end

  it "matches another socket directory's path" do
    expect(password(host: '/var/sockets', user: 'carol')).to eq('carol-socket')
  end

  it 'returns nil when the file is missing' do
    missing = described_class.new(File.join(directory, 'missing'))

    expect(missing.password_for(host: 'db.example.com', port: 5432, database: 'shop', user: 'alice')).to be_nil
  end

  it 'ignores a file others can read, like libpq' do
    expect(without_warnings { password(mode: 0o644) }).to be_nil
  end

  it 'warns about a file others can read, in libpq words' do
    expect { password(mode: 0o644) }
      .to output(/WARNING: password file ".*" has group or world access; permissions should be u=rw \(0600\) or less/)
      .to_stderr
  end
end
