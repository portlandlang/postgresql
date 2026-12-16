# PostgreSQL (a Ruby gem)

A PostgreSQL client for Ruby, written in Ruby.

The gem has no `C` extensions of its own. And it doesn’t use `libpq`. It uses [PostgreSQL’s wire protocol](https://postgresql.org/docs/current/protocol-overview.html) directly over Ruby’s own sockets. Where it needs TLS or cryptography, it uses Ruby’s standard library (`socket` and `openssl`).

## Status

⚠️ Early. Nothing to see here. ⛔️

## Requirements

- Ruby 4.0+
- PostgreSQL 18+

## Installation

The gem isn’t released on RubyGems.org. The `postgresql` [gem there](https://rubygems.org/gems/postgresql) is a different project: [schneems/postgresql](https://github.com/schneems/postgresql), which requires `pg`. To install _this_ gem, you can install it [from GitHub](https://github.com/portlandlang/postgresql).

Add it to your application’s `Gemfile`, from your terminal:

```sh
# shell
bundle add postgresql --github portlandlang/postgresql
```

Or add the line yourself:

```ruby
# Gemfile
gem 'postgresql', github: 'portlandlang/postgresql'
```

Then install it with Bundler, from your terminal:

```sh
# shell
bundle install
```

## Usage

⚠️ Nothing to see here. ⛔️

```ruby
require 'postgresql'

PostgreSQL::VERSION # => '3.0.0'
```

## History

This repository is a fork of [schneems/postgresql](https://github.com/schneems/postgresql). Version 1.0.0 of that gem required `pg`, so that putting `gem 'postgresql'` in a `Gemfile` by mistake still worked. This rewrite starts at `3.0.0`. That leaves room for a 2.x release of the original gem, for example one that warns users before they move to this one.

## Development

```sh
script/setup                   # set up the project after cloning it
script/update                  # bring dependencies up to date after pulling
script/test                    # run the specs and RuboCop
script/server                  # run a throwaway PostgreSQL server; Ctrl-C removes it
script/record-sessions         # re-record the protocol fixtures in spec/fixtures/sessions/
script/generate-server-errors  # regenerate the error classes from PostgreSQL's errcodes.txt
script/console                 # start IRB with the gem loaded
script/cibuild                 # what CI runs: set up, then test
script/benchmark               # compare with pg on a throwaway server
```

The benchmarks have their own bundle, in `benchmark/`, so `pg` isn't one of the gem's development dependencies.

## Contributing

Bug reports and pull requests are welcome at [portlandlang/postgresql](https://github.com/portlandlang/postgresql). Report bugs in [issues](https://github.com/portlandlang/postgresql/issues).

Everyone taking part in the project is expected to follow the [code of conduct](CODE_OF_CONDUCT.md).

## License

MIT. The license keeps the copyright notice of the original `postgresql` gem. See [LICENSE.md](LICENSE.md).
