## [Unreleased]

- Rebuild from scratch as a pure Ruby PostgreSQL client, starting at 3.0.0. Version 1.0.0 was a wrapper that required `pg`.
- Rename the module to `PostgreSQL`.
- Require Ruby 4.0 or newer.
- Add `PostgreSQL::Protocol`: encodes the frontend messages for startup, simple queries and terminating, and reads and decodes the backend messages for startup, query results, errors and notices.
