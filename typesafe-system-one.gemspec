# frozen_string_literal: true

require_relative 'lib/typesafe/system_one/version'

Gem::Specification.new do |spec|
  spec.name = 'typesafe-system-one'
  spec.version = TypeSafe::SystemOne::VERSION
  spec.authors = ['NichiyaOba']
  spec.summary = 'Unofficial, experimental Ruby client for the TypeSafe AI System One API'
  spec.description = 'An unofficial community Ruby client for the TypeSafe AI System One API ' \
                     '(choice, score, noul and box questions). Experimental; not affiliated with TypeSafe.'
  spec.homepage = 'https://github.com/NichiyaOba/typesafe-sdk-ruby'
  spec.license = 'MIT'
  spec.required_ruby_version = '>= 3.3'

  spec.metadata = {
    'source_code_uri' => spec.homepage,
    'changelog_uri' => "#{spec.homepage}/blob/main/CHANGELOG.md",
    'rubygems_mfa_required' => 'true'
  }

  spec.files = Dir['lib/**/*.rb'] + %w[README.md LICENSE.txt CHANGELOG.md]
  spec.require_paths = ['lib']

  spec.add_dependency 'faraday', '~> 2.0'
end
