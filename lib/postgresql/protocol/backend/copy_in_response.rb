# frozen_string_literal: true

module PostgreSQL
  module Protocol
    module Backend
      # The server is ready for COPY FROM STDIN's data, as CopyData, then
      # CopyDone or CopyFail. format is :text or :binary, overall;
      # column_formats has one for each column.
      CopyInResponse = Data.define(:format, :column_formats)
    end
  end
end
