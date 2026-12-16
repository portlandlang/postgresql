# frozen_string_literal: true

# Roles on a ThrowawayServer that must log in with a password, where everyone
# else is trusted. Each uses a different pg_hba.conf method:
#
# - md5_user:      "md5"
# - password_user: "password", which sends the password in cleartext
# - scram_user:    "scram-sha-256"
class PasswordRoles
  MD5_USER      = 'md5_user'
  PASSWORD      = 'swordfish'
  PASSWORD_USER = 'password_user'
  SCRAM_USER    = 'scram_user'

  # Role => pg_hba.conf method.
  METHODS = {
    MD5_USER => 'md5',
    PASSWORD_USER => 'password',
    SCRAM_USER => 'scram-sha-256'
  }.freeze

  def md5_user      = MD5_USER
  def password      = PASSWORD
  def password_user = PASSWORD_USER
  def scram_user    = SCRAM_USER

  # The lines to put above initdb's trust lines in pg_hba.conf, which uses
  # the first line that matches.
  def hba_lines(host:)
    METHODS.flat_map do |role, method|
      ["local all #{role} #{method}", "host all #{role} #{host}/32 #{method}"]
    end
  end

  # SQL that creates the roles. Passwords are stored as SCRAM secrets, the
  # default, which the "password" method can check too. The md5 method
  # switches to SCRAM when the password is stored as a SCRAM secret, so
  # md5_user's is stored as an MD5 hash (PostgreSQL 18 warns that this is
  # deprecated).
  def sql
    <<~SQL
      create role #{PASSWORD_USER} login password '#{PASSWORD}';
      create role #{SCRAM_USER} login password '#{PASSWORD}';
      set password_encryption = 'md5';
      create role #{MD5_USER} login password '#{PASSWORD}';
    SQL
  end
end
