# frozen_string_literal: true

# Roles on a ThrowawayServer that must log in with a password, where everyone
# else is trusted. password_user uses pg_hba.conf's "password" (cleartext)
# method.
class PasswordRoles
  PASSWORD      = 'swordfish'
  PASSWORD_USER = 'password_user'

  def password      = PASSWORD
  def password_user = PASSWORD_USER

  # The lines to put above initdb's trust lines in pg_hba.conf, which uses
  # the first line that matches.
  def hba_lines(host:)
    [
      "local all #{PASSWORD_USER} password",
      "host all #{PASSWORD_USER} #{host}/32 password"
    ]
  end

  # SQL that creates the roles.
  def sql = "create role #{PASSWORD_USER} login password '#{PASSWORD}'"
end
