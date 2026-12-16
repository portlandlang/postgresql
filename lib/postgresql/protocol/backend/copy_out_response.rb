# frozen_string_literal: true

module PostgreSQL
  module Protocol
    module Backend
      # The server is about to send COPY TO STDOUT's data, as CopyData, then
      # CopyDone. format is :text or :binary, overall; column_formats has one
      # for each column.
      CopyOutResponse = Data.define(:format, :column_formats)
    end
  end
end
