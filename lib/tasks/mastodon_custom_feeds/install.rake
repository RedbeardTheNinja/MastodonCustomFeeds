# frozen_string_literal: true

namespace :mastodon_custom_feeds do
  namespace :install do
    desc 'Copy custom feeds frontend source files into the host application'
    task javascript: :environment do
      gem_js  = MastodonCustomFeeds::Engine.root.join('app', 'javascript', 'mastodon')
      host_js = Rails.root.join('app', 'javascript', 'mastodon')

      FileUtils.cp_r("#{gem_js}/.", host_js.to_s)
      puts "Copied mastodon-custom-feeds frontend files into #{host_js}"

      # Host-owned extension file: created once, never overwritten.
      local_extensions = host_js.join('features', 'custom_feeds_settings', 'extensions.local.ts')
      unless local_extensions.exist?
        File.write(local_extensions, <<~TS)
          // Register custom feed types, step option editors and header buttons here.
          // This file belongs to your app and is never overwritten by
          // `bin/rails mastodon_custom_feeds:install:javascript`. See extensions.ts.

          export {};
        TS
        puts "Created #{local_extensions}"
      end

      puts 'Remember to rebuild the frontend: yarn build:production'
    end
  end
end
