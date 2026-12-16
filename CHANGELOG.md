## [Unreleased]

- Rebuild from scratch as a pure Ruby PostgreSQL client, starting at 3.0.0. Version 1.0.0 was a wrapper that required `pg`.
- Rename the module to `PostgreSQL`.
- Require Ruby 4.0 or newer.
- Add `PostgreSQL::Protocol`: encodes the frontend messages for startup, simple queries and terminating, and reads and decodes the backend messages for startup, query results, errors and notices.
- Add `PostgreSQL.connect` and `PostgreSQL::Connection`: connect over TCP with a `postgresql://` URL or keyword options (`host`, `port`, `user`, `database`, `application_name`), finish startup on servers that trust the connection, and close it. Connection failures raise `PostgreSQL::ConnectionError`; errors reported by the server raise `PostgreSQL::ServerError`, with its SQLSTATE as `#code`.
- Add `Connection#query` for simple queries. It returns a `PostgreSQL::Result` with `#columns`, `#rows` (values as strings, `nil` for NULL), `#command_tag` and `#affected_rows`, and is Enumerable over rows as Hashes. With several statements, it returns the last one's result. It tracks `#transaction_status` and server parameter changes, and works inside a Fiber scheduler.
- Raise a `ServerError` subclass for each SQLSTATE, under the class for its first two characters (e.g. `PostgreSQL::DivisionByZero < PostgreSQL::DataException`), generated from PostgreSQL 18's `errcodes.txt`. Error messages include the server's DETAIL and HINT.
- Return text in the connection's client encoding: row values, column names, command tags, parameters, error and notice fields. `Connection#encoding` is the matching Ruby Encoding. Queries are converted to it, and it follows `SET client_encoding`. `SQL_ASCII` gives binary strings.
- Add `Connection#on_notice` to handle server notices as `PostgreSQL::Notice`s. By default they're printed to stderr, like libpq does.
- Connect over a Unix socket when `host` is a directory (e.g. `host: '/tmp'`, or `?host=/tmp` in a URL), using its `.s.PGSQL.<port>` socket. With no host, connect to the local Unix socket like libpq does, looking in `/run/postgresql`, `/var/run/postgresql` and `/tmp`.
- Read `PGHOST`, `PGPORT`, `PGUSER`, `PGDATABASE` and `PGAPPNAME` as defaults, like libpq: keyword options win over the URL, which wins over the environment. Empty variables are ignored.
- Add the `connect_timeout` setting (keyword option, URL parameter or `PGCONNECT_TIMEOUT`): the most seconds to spend connecting, startup included, after which `PostgreSQL::ConnectionError` is raised with "timeout expired". Zero or less waits indefinitely, like libpq.
- Add the `password` setting (keyword option, `user:password@` in a URL, the `password` URL parameter, or `PGPASSWORD`), and log in with it when the server asks for a cleartext password. A wrong password raises `PostgreSQL::InvalidPassword`; none at all raises `PostgreSQL::ConnectionError`. `ConnectionSettings#inspect` shows `password=[FILTERED]`.
- Add `PostgreSQL.crypto`, where password authentication gets SHA-256, HMAC and PBKDF2 from. It defaults to `PostgreSQL::OpenSSLCrypto` (Ruby's `openssl`), and takes any object with the same methods.
