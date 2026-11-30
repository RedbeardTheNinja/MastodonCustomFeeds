# frozen_string_literal: true

module MastodonCustomFeeds
  class Engine < ::Rails::Engine
    # Do not isolate namespace — CustomFeeds::* loads into the shared namespace
    # so Mastodon's own classes can reference them without a gem prefix.

    # Recurring jobs, merged into sidekiq-scheduler's schedule so the host's
    # config/sidekiq.yml does not need editing. Entries already present in the
    # host schedule under the same name win.
    SIDEKIQ_SCHEDULE = {
      'custom_feeds_pull_sources' => {
        'every' => '5m',
        'class' => 'CustomFeeds::SchedulePullSourcesWorker',
        'queue' => 'scheduler',
      },
      'custom_feeds_time_based_removal' => {
        'every' => '5m',
        'class' => 'CustomFeeds::TimeBasedRemovalWorker',
        'queue' => 'scheduler',
      },
      'custom_feeds_stats_collector' => {
        'every' => '5m',
        'class' => 'CustomFeeds::StatsCollectorWorker',
        'queue' => 'scheduler',
      },
    }.freeze

    initializer 'mastodon_custom_feeds.migrations' do |app|
      unless app.root.to_s == root.to_s
        config.paths['db/migrate'].expanded.each do |path|
          app.config.paths['db/migrate'] << path
        end
      end
    end

    # Prepended so these match before Mastodon's catch-all route.
    initializer 'mastodon_custom_feeds.routes' do |app|
      app.routes.prepend do
        namespace :api, format: false do
          namespace :v1 do
            resources :custom_feeds, only: [:index, :create, :show, :update, :destroy]
          end
        end

        # Served by the React app (see Mastodon's config/routes/web_app.rb)
        get '/custom_feeds', to: 'home#index'
      end
    end

    initializer 'mastodon_custom_feeds.sidekiq_schedule' do
      Sidekiq.configure_server do |sidekiq|
        scheduler = (sidekiq[:scheduler] ||= {})
        schedule  = (scheduler[:schedule] ||= {})
        SIDEKIQ_SCHEDULE.each do |name, job|
          schedule[name] = job unless schedule.key?(name) || schedule.key?(name.to_sym)
        end
      end
    end

    # Collectors (PrometheusExporter::Server::TypeCollector instances) to add to
    # Mastodon's embedded exporter. Host apps may append their own from an
    # initializer: MastodonCustomFeeds::Engine.prometheus_collectors << MyCollector.new
    mattr_accessor :prometheus_collectors, default: []

    def self.prometheus_local?
      ENV['MASTODON_PROMETHEUS_EXPORTER_ENABLED'] == 'true' &&
        ENV['MASTODON_PROMETHEUS_EXPORTER_LOCAL'] == 'true'
    end

    # Register collectors with Mastodon's embedded exporter
    # (MASTODON_PROMETHEUS_EXPORTER_LOCAL=true). LocalServer.setup! runs in each
    # Puma worker and in Sidekiq, after which the default client holds the collector.
    initializer 'mastodon_custom_feeds.prometheus' do
      next unless self.class.prometheus_local?

      require 'mastodon/prometheus_exporter/local_server'
      require 'mastodon_custom_feeds/prometheus_collector'

      prometheus_collectors << MastodonCustomFeeds::PrometheusCollector.new
      Mastodon::PrometheusExporter::LocalServer.singleton_class.prepend(LocalServerHook)
    end

    module LocalServerHook
      def setup!
        super
        client = ::PrometheusExporter::Client.default
        return unless client.respond_to?(:collector)

        MastodonCustomFeeds::Engine.prometheus_collectors.each { |c| client.collector.register_collector(c) }
      end
    end

    config.to_prepare do
      CustomFeeds::FeedTypes::Standard.register!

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
