# frozen_string_literal: true

module PostgreSQL
  Notice = Data.define(:fields)

  # A warning or informational message from the server (a NoticeResponse),
  # such as RAISE NOTICE in PL/pgSQL. fields has everything the server sent,
  # by name (see Protocol::Backend::ErrorResponse).
  class Notice
    # The SQLSTATE, e.g. "01000" for a warning.
    def code = fields[:code]

    def detail = fields[:detail]

    def hint = fields[:hint]

    def message = fields[:message]

    # WARNING, NOTICE, DEBUG, INFO or LOG.
    def severity = fields[:severity]

    # "NOTICE:  hello", the way libpq prints notices.
    def to_s = "#{severity}:  #{message}"
  end
end
