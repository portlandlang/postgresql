# frozen_string_literal: true

# Roles on a ThrowawayServer that must log in with a password, where everyone
# else is trusted. Each uses a different pg_hba.conf method:
#
# - password_user: "password", which sends the password in cleartext
# - scram_user:    "scram-sha-256"
class PasswordRoles
  PASSWORD      = 'swordfish'
  PASSWORD_USER = 'password_user'
  SCRAM_USER    = 'scram_user'

  # Role => pg_hba.conf method.
  METHODS = {
    PASSWORD_USER => 'password',
    SCRAM_USER => 'scram-sha-256'
  }.freeze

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
  # default, which the "password" method can check too.
  def sql = METHODS.keys.map { "create role #{it} login password '#{PASSWORD}';" }.join(' ')
end
