# frozen_string_literal: true

# Require Registerable eagerly so it's available before Zeitwerk autoloading
# starts. Base classes in the host app may include it at class-definition time.
require 'custom_feeds/registerable'
require 'custom_feeds/interactions'
require 'mastodon_custom_feeds/engine'
