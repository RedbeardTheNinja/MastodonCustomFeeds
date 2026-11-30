# frozen_string_literal: true

Gem::Specification.new do |spec|
  spec.name    = 'mastodon-custom-feeds'
  spec.version = '0.1.0'
  spec.authors = ['antyppdet']
  spec.summary = 'Configurable feed pipelines for Mastodon — pull from remote servers, filter by tags, create a New To Me feed, and more'
  spec.homepage = 'https://github.com/RedbeardTheNinja/MastodonCustomFeeds'
  spec.license = 'AGPL-3.0'

  spec.files         = Dir['lib/**/*', 'app/**/*', 'db/**/*', 'config/**/*']
  spec.require_paths = ['lib']

  spec.required_ruby_version = '>= 3.3'

  spec.add_dependency 'rails', '>= 7.2'
  spec.add_dependency 'sidekiq', '>= 7'
end
