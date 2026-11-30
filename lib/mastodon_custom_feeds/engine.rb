# frozen_string_literal: true

module MastodonCustomFeeds
  class Engine < ::Rails::Engine
    # Do not isolate namespace — CustomFeeds::* loads into the shared namespace
    # so Mastodon's own classes can reference them without a gem prefix.

    rake_tasks do
      Dir["#{root}/lib/tasks/**/*.rake"].sort.each { |f| load f }
    end

    initializer 'mastodon_custom_feeds.migrations' do |app|
      unless app.root.to_s == root.to_s
        config.paths['db/migrate'].expanded.each do |path|
          app.config.paths['db/migrate'] << path
        end
      end
    end

    config.to_prepare do
      CustomFeeds::Sources::FollowedPosts.register!
      CustomFeeds::Sources::RemoteTagTimeline.register!
      CustomFeeds::Sources::RemotePublicTimeline.register!

      CustomFeeds::Filters::InteractedPosts.register!
      CustomFeeds::Filters::BlockedTags.register!
      CustomFeeds::Filters::FriendsLiked.register!
      CustomFeeds::Filters::FollowedAccounts.register!
      CustomFeeds::Filters::HomeFilters.register!

      CustomFeeds::RemovalStrategies::OnInteraction.register!
      CustomFeeds::RemovalStrategies::TimeBased.register!

      CustomFeeds::OverflowStrategies::OldestFirst.register!

      Api::V1::Timelines::ListController.prepend(CustomFeeds::ListControllerConcern)
      FeedInsertWorker.prepend(CustomFeeds::FeedInsertConcern)
      Favourite.include(CustomFeeds::FavouriteConcern)
      Status.include(CustomFeeds::StatusConcern)
    end
  end
end
