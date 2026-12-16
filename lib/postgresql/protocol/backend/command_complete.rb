# frozen_string_literal: true

module PostgreSQL
  module Protocol
    module Backend
      # A statement finished. The tag names the command, often with a row
      # count: "SELECT 2", "INSERT 0 1", "CREATE TABLE".
      CommandComplete = Data.define(:tag)
    end
  end
end
