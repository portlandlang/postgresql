# frozen_string_literal: true

# Roles on a ThrowawayServer that can't just log in, where everyone else is
# trusted. Each uses a different pg_hba.conf method:
#
# - cert_user:       "cert", over TLS only, with a client certificate
# - md5_user:        "md5"
# - password_user:   "password", which sends the password in cleartext
# - plaintext_user:  "trust" without TLS; rejected over TLS
# - scram_user:      "scram-sha-256"
# - tls_user:        "trust" over TLS; rejected without
#
# And read_only_user, trusted, whose sessions are read-only by default.
class Roles
  CERT_USER      = 'cert_user'
  MD5_USER       = 'md5_user'
  PASSWORD       = 'swordfish'
  PASSWORD_USER  = 'password_user'
  PLAINTEXT_USER = 'plaintext_user'
  READ_ONLY_USER = 'read_only_user'
  SCRAM_USER     = 'scram_user'
  TLS_USER       = 'tls_user'

  # Password role => pg_hba.conf method.
  PASSWORD_METHODS = {
    MD5_USER => 'md5',
    PASSWORD_USER => 'password',
    SCRAM_USER => 'scram-sha-256'
  }.freeze

  # The roles' names, and their password, for Roles and ThrowawayServer.
  module Names
    def cert_user      = CERT_USER
    def md5_user       = MD5_USER
    def password       = PASSWORD
    def password_user  = PASSWORD_USER
    def plaintext_user = PLAINTEXT_USER
    def read_only_user = READ_ONLY_USER
    def scram_user     = SCRAM_USER
    def tls_user       = TLS_USER
  end
  include Names

  # The lines to put above initdb's trust lines in pg_hba.conf, which uses
  # the first line that matches. The cert method checks that the client
  # certificate's common name is the role's name.
  def hba_lines(host:)
    password_lines = PASSWORD_METHODS.flat_map do |role, method|
      ["local all #{role} #{method}", "host all #{role} #{host}/32 #{method}"]
    end
    [
      *password_lines,
      "hostssl all #{CERT_USER} #{host}/32 cert",
      "hostssl all #{PLAINTEXT_USER} #{host}/32 reject",
      "hostnossl all #{TLS_USER} #{host}/32 reject"
    ]
  end

  # SQL that creates the roles. Passwords are stored as SCRAM secrets, the
  # default, which the "password" method can check too. The md5 method
  # switches to SCRAM when the password is stored as a SCRAM secret, so
  # md5_user's is stored as an MD5 hash (PostgreSQL 18 warns that this is
  # deprecated).
  def sql
    <<~SQL
      create role #{CERT_USER} login;
      create role #{PLAINTEXT_USER} login;
      create role #{READ_ONLY_USER} login;
      alter role #{READ_ONLY_USER} set default_transaction_read_only = on;
      create role #{TLS_USER} login;
      create role #{PASSWORD_USER} login password '#{PASSWORD}';
      create role #{SCRAM_USER} login password '#{PASSWORD}';
      set password_encryption = 'md5';
      create role #{MD5_USER} login password '#{PASSWORD}';
    SQL
  end
end
