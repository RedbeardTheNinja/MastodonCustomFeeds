# frozen_string_literal: true

# Type collector for custom feed metrics (sent by CustomFeeds::Metrics with
# type: 'custom_feed'). Has no Rails dependencies so it can be loaded either:
#   1. by the engine, into Mastodon's embedded exporter
#      (MASTODON_PROMETHEUS_EXPORTER_LOCAL=true), or
#   2. by a standalone prometheus_exporter server:
#      prometheus_exporter -a $(bundle exec gem contents mastodon-custom-feeds | grep prometheus_collector.rb)

require 'prometheus_exporter'
require 'prometheus_exporter/server'

module MastodonCustomFeeds
  class PrometheusCollector < ::PrometheusExporter::Server::TypeCollector
    def initialize
      super
      @inserts = ::PrometheusExporter::Metric::Counter.new(
        'custom_feed_inserts_total',
        'Statuses that passed a custom feed pipeline, by feed type and outcome'
      )
      @pull_source_fetched = ::PrometheusExporter::Metric::Counter.new(
        'custom_feed_pull_source_fetched_total',
        'Posts fetched from remote pull sources, by feed type'
      )
      @pull_source_runs = ::PrometheusExporter::Metric::Counter.new(
        'custom_feed_pull_source_runs_total',
        'Completed pull source runs, by feed type and number of fetch attempts'
      )
      @redis_memory = ::PrometheusExporter::Metric::Gauge.new(
        'custom_feed_redis_memory_bytes',
        'Estimated Redis memory used by feed keys, by feed type'
      )
      @redis_count = ::PrometheusExporter::Metric::Gauge.new(
        'custom_feed_redis_feed_count',
        'Number of feed keys in Redis, by feed type'
      )
      @pg_table_bytes = ::PrometheusExporter::Metric::Gauge.new(
        'custom_feed_pg_table_bytes',
        'PostgreSQL total relation size (table + indexes) for custom feed tables'
      )
    end

    def type
      'custom_feed'
    end

    def collect(obj)
      case obj['metric']
      when 'insert'
        @inserts.observe(1, 'feed_type' => obj['feed_type'], 'result' => obj['result'])
      when 'pull_source_fetched'
        @pull_source_fetched.observe(obj['count'].to_i, 'feed_type' => obj['feed_type'])
      when 'pull_source_run'
        @pull_source_runs.observe(1, 'feed_type' => obj['feed_type'], 'attempts' => obj['attempts'].to_s)
      when 'redis_memory'
        @redis_memory.observe(obj['value'].to_i, 'feed_type' => obj['feed_type'])
      when 'redis_count'
        @redis_count.observe(obj['value'].to_i, 'feed_type' => obj['feed_type'])
      when 'pg_table_bytes'
        @pg_table_bytes.observe(obj['value'].to_i, 'table_name' => obj['table'])
      end
    end

    def metrics
      [@inserts, @pull_source_fetched, @pull_source_runs, @redis_memory, @redis_count, @pg_table_bytes]
    end
  end
end
