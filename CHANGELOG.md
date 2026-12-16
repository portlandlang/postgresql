## [Unreleased]

- Rebuild from scratch as a pure Ruby PostgreSQL client, starting at 3.0.0. Version 1.0.0 was a wrapper that required `pg`.
- Rename the module to `PostgreSQL`.
- Require Ruby 4.0 or newer.
- Add `PostgreSQL::Protocol`: encodes the frontend messages for startup, simple queries and terminating, and reads and decodes the backend messages for startup, query results, errors and notices.
- Add `PostgreSQL.connect` and `PostgreSQL::Connection`: connect over TCP with a `postgresql://` URL or keyword options (`host`, `port`, `user`, `database`, `application_name`), finish startup on servers that trust the connection, and close it. Connection failures raise `PostgreSQL::ConnectionError`; errors reported by the server raise `PostgreSQL::ServerError`, with its SQLSTATE as `#code`.
- Add `Connection#query` for simple queries. It returns a `PostgreSQL::Result` with `#columns`, `#rows` (values as strings, `nil` for NULL), `#command_tag` and `#affected_rows`, and is Enumerable over rows as Hashes. With several statements, it returns the last one's result. It tracks `#transaction_status` and server parameter changes, and works inside a Fiber scheduler.
