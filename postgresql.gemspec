# frozen_string_literal: true

require_relative 'lib/postgresql/version'

Gem::Specification.new do |spec|
  spec.name     = 'postgresql'
  spec.version  = PostgreSQL::VERSION
  spec.authors  = ['Richard Schneeman @schneems',               'Shane Becker @veganstraightedge']
  spec.email    = ['richard.schneeman+no-recruiters@gmail.com', 'veganstraightedge@gmail.com']
  spec.summary  = 'A pure Ruby PostgreSQL client'
  spec.homepage = 'https://github.com/portlandlang/postgresql'
  spec.license  = 'MIT'

  spec.required_ruby_version = '>= 4.0'

  # Blocks `gem push` and `rake release` to RubyGems.org. The `postgresql` name
  # there belongs to the original gem; don't release without coordinating first.
  spec.metadata['allowed_push_host']     = "TODO: Set to your gem server 'https://example.com'"
  spec.metadata['homepage_uri']          = spec.homepage
  spec.metadata['source_code_uri']       = 'https://github.com/portlandlang/postgresql'
  spec.metadata['changelog_uri']         = 'https://github.com/portlandlang/postgresql/blob/main/CHANGELOG.md'
  spec.metadata['rubygems_mfa_required'] = 'true'

  # Specify which files should be added to the gem when it is released.
  # The `git ls-files -z` loads the files in the RubyGem that have been added into git.
  gemspec = File.basename(__FILE__)
  spec.files = IO.popen(%w[git ls-files -z], chdir: __dir__, err: IO::NULL) do |ls|
    ls.readlines("\x0", chomp: true).reject do |f|
      (f == gemspec) ||
        f.start_with?(*%w[script/ Gemfile .gitignore .rspec spec/ .github/ .rubocop.yml])
    end
  end
  spec.bindir        = 'exe'
  spec.executables   = spec.files.grep(%r{\Aexe/}) { |f| File.basename(f) }
  spec.require_paths = ['lib']

  # BigDecimal, for decoding numeric values. A bundled gem, not a default one,
  # since Ruby 3.4.
  spec.add_dependency 'bigdecimal', '~> 4.1', '>= 4.1.4'

  # SASLprep (RFC 4013) for SCRAM passwords that aren't ASCII.
  spec.add_dependency 'net-imap', '~> 0.6', '>= 0.6.9'

  # For more information and examples about making a new gem, check out our
  # guide at: https://guides.rubygems.org/make-your-own-gem/
end
