# frozen_string_literal: true

require 'fileutils'
require 'open3'
require 'socket'
require 'tmpdir'
require_relative 'password_roles'

# A PostgreSQL server for specs and fixture recording: a fresh cluster in a
# temporary directory, on a free port, trusting every local connection as the
# postgres role. It never touches a developer's own server.
#
# The PasswordRoles are the exception: they have to log in with a password.
#
# Needs PostgreSQL's initdb, pg_ctl, postgres and psql on the PATH.
class ThrowawayServer
  class Error < StandardError; end

  DATABASE        = 'postgres'
  HOST            = '127.0.0.1'
  MINIMUM_VERSION = 18
  USER            = 'postgres'

  attr_reader :directory, :port

  def database = DATABASE
  def host     = HOST
  def user     = USER

  def md5_user      = password_roles.md5_user
  def password      = password_roles.password
  def password_user = password_roles.password_user
  def scram_user    = password_roles.scram_user

  # The directory holding the server's Unix socket.
  def socket_directory = directory

  def start
    check_version
    @directory = Dir.mktmpdir('postgresql-', '/tmp')
    @port = free_port
    initialize_cluster
    require_passwords
    start_server
    create_password_roles
    self
  end

  def stop
    return unless directory

    stop_server if running?
    FileUtils.rm_rf(directory)
    @directory = nil
  end

  private

  def check_version
    output = run('postgres', '--version')
    version = output[/\(PostgreSQL\) (\d+)/, 1].to_i
    return if version >= MINIMUM_VERSION

    raise Error, "PostgreSQL #{MINIMUM_VERSION}+ is needed, but the postgres on the PATH is: #{output.strip}"
  end

  def create_password_roles
    run('psql',
        '--no-psqlrc',
        '--quiet',
        "--host=#{directory}",
        "--port=#{port}",
        "--username=#{USER}",
        "--dbname=#{DATABASE}",
        "--command=#{password_roles.sql}")
  end

  def data_directory = File.join(directory, 'data')

  def free_port
    server = TCPServer.new(HOST, 0)
    server.addr[1]
  ensure
    server&.close
  end

  def initialize_cluster
    run('initdb',
        '--auth=trust',
        '--encoding=UTF8',
        '--locale=C',
        '--no-sync',
        "--pgdata=#{data_directory}",
        "--username=#{USER}")
  end

  def log_path = File.join(directory, 'server.log')

  def password_roles = PasswordRoles.new

  def require_passwords
    path = File.join(data_directory, 'pg_hba.conf')
    lines = password_roles.hba_lines(host: HOST)
    File.write(path, "#{lines.join("\n")}\n#{File.read(path)}")
  end

  def run(*command)
    output, status = Open3.capture2e(*command)
    raise Error, "#{command.join(' ')} failed:\n#{output}" unless status.success?

    output
  end

  def running? = File.exist?(File.join(data_directory, 'postmaster.pid'))

  def server_options
    [
      "-c port=#{port}",
      "-c listen_addresses=#{HOST}",
      "-c unix_socket_directories=#{directory}",
      '-c fsync=off',
      '-c timezone=UTC'
    ].join(' ')
  end

  def start_server
    run('pg_ctl',
        'start',
        '--wait',
        "--pgdata=#{data_directory}",
        "--log=#{log_path}",
        "--options=#{server_options}")
  end

  def stop_server
    run('pg_ctl',
        'stop',
        '--wait',
        '--mode=immediate',
        "--pgdata=#{data_directory}")
  end
end
