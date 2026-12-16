# frozen_string_literal: true

# Recorded protocol sessions in spec/fixtures/sessions/, made by
# script/record-sessions. Each session has the bytes psql sent (frontend) and
# the bytes the server sent back (backend).
module SessionFixtures
  SESSIONS = File.expand_path('../fixtures/sessions', __dir__)

  def session_bytes(name, side) = File.binread(session_path(name, side))

  def session_path(name, side) = File.join(SESSIONS, name, "#{side}.bin")
end
