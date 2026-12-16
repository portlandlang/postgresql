# frozen_string_literal: true

require 'fileutils'
require 'open3'
require 'socket'
require 'tmpdir'
require_relative 'certificates'
require_relative 'roles'

# A PostgreSQL server for specs and fixture recording: a fresh cluster in a
# temporary directory, on a free port, trusting every local connection as the
# postgres role. It never touches a developer's own server.
#
# The Roles are the exception: each has to log in some other way.
#
# It serves TLS too, with fresh Certificates in its directory.
#
# Needs PostgreSQL's initdb, pg_ctl, postgres and psql on the PATH.
class ThrowawayServer
  class Error < StandardError; end

  DATABASE        = 'postgres'
  HOST            = '127.0.0.1'
  MINIMUM_VERSION = 18
  USER            = 'postgres'

  attr_reader :certificates, :directory, :port

  def database = DATABASE
  def host     = HOST
  def user     = USER

  def cert_user      = roles.cert_user
  def md5_user       = roles.md5_user
  def password       = roles.password
  def password_user  = roles.password_user
  def plaintext_user = roles.plaintext_user
  def scram_user     = roles.scram_user
  def tls_user       = roles.tls_user

  # The directory holding the server's Unix socket.
  def socket_directory = directory

  def start
    check_version
    @directory = Dir.mktmpdir('postgresql-', '/tmp')
    @port = free_port
    initialize_cluster
    @certificates = Certificates.new(directory, client_user: cert_user).write
    add_role_logins
    start_server
    create_roles
    self
  end

  def stop
    return unless directory

    stop_server if running?
    FileUtils.rm_rf(directory)
    @directory = nil
  end

  private

  def add_role_logins
    path = File.join(data_directory, 'pg_hba.conf')
    lines = roles.hba_lines(host: HOST)
    File.write(path, "#{lines.join("\n")}\n#{File.read(path)}")
  end

  def check_version
    output = run('postgres', '--version')
    version = output[/\(PostgreSQL\) (\d+)/, 1].to_i
    return if version >= MINIMUM_VERSION

    raise Error, "PostgreSQL #{MINIMUM_VERSION}+ is needed, but the postgres on the PATH is: #{output.strip}"
  end

  def create_roles
    run('psql',
        '--no-psqlrc',
        '--quiet',
        "--host=#{directory}",
        "--port=#{port}",
        "--username=#{USER}",
        "--dbname=#{DATABASE}",
        "--command=#{roles.sql}")
  end

  def data_directory = File.join(directory, 'data')

  def free_port = Addrinfo.tcp(HOST, 0).bind { it.local_address.ip_port }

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

  def roles = Roles.new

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
      '-c timezone=UTC',
      *certificates.server_options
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
