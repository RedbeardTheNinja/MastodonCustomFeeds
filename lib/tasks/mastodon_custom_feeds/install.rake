# frozen_string_literal: true

namespace :mastodon_custom_feeds do
  namespace :install do
    desc 'Copy custom feeds frontend source files into the host application'
    task :javascript do
      gem_js  = MastodonCustomFeeds::Engine.root.join('app', 'javascript', 'mastodon')
      host_js = Rails.root.join('app', 'javascript', 'mastodon')

      FileUtils.cp_r("#{gem_js}/.", host_js.to_s)

      puts "Copied mastodon-custom-feeds frontend files into #{host_js}"
      puts 'Remember to rebuild the frontend: yarn build:production'
    end
  end
end
