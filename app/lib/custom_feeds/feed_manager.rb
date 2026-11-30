# frozen_string_literal: true

require 'singleton'

module CustomFeeds
  class FeedManager
    include Singleton
    include Redisable

    # Redis key for a given list's custom feed.
    # @param [Integer] list_id
    # @return [String]
    def key(list_id)
      "feed:custom:#{list_id}"
    end

    # Redis key for the insertion-time hash: status_id (string) → unix timestamp.
    # Used by TimeBasedRemovalWorker to track how long each post has been in the feed.
    # @param [Integer] list_id
    # @return [String]
    def inserted_at_key(list_id)
      "feed:custom:#{list_id}:inserted_at"
    end

    # Add a status to a custom feed, respecting the config's overflow strategy.
    # Returns false without inserting if the overflow strategy blocks capacity.
    # @param [CustomFeedConfig] config
    # @param [Status] status
    # @return [Boolean]
    def push(config, status)
      overflow = overflow_strategy_for(config)
      feed_key = key(config.list_id)
      max      = ::FeedManager::MAX_ITEMS

      if overflow.at_capacity?(redis.zcard(feed_key), max)
        Rails.logger.debug do
          "CustomFeeds: feed #{config.list_id} at capacity (overflow=#{overflow.class.name}), dropping status #{status.id}"
        end
        return false
      end

      redis.zadd(feed_key, status.id, status.id)
      redis.hset(inserted_at_key(config.list_id), status.id, Time.now.to_i)
      overflow.trim(redis, feed_key, max)
      true
    end

    # Delete all Redis keys associated with a custom feed.
    # Called when a CustomFeedConfig is destroyed.
    # @param [Integer] list_id
    # @return [void]
    def delete_feed(list_id)
      redis.del(key(list_id), inserted_at_key(list_id))
      Rails.logger.info("CustomFeeds: deleted Redis keys for list #{list_id}")
    end

    # Remove a single status ID from a custom feed.
    # @param [CustomFeedConfig] config
    # @param [Integer] status_id
    # @return [void]
    def remove(config, status_id)
      redis.zrem(key(config.list_id), status_id)
      redis.hdel(inserted_at_key(config.list_id), status_id)
    end

    # Push a status and publish a streaming update event on the list channel.
    # @param [CustomFeedConfig] config
    # @param [Status] status
    # @return [void]
    def push_and_stream(config, status)
      return unless push(config, status)

      redis.publish(
        "timeline:list:#{config.list_id}",
        JSON.generate({ event: :update, payload: InlineRenderer.render(status, nil, :status) }.as_json)
      )
    end

    # Remove status IDs from a custom feed and publish streaming delete events.
    # @param [CustomFeedConfig] config
    # @param [Array<Integer>] ids
    # @return [void]
    def remove_and_stream(config, ids)
      channel = "timeline:list:#{config.list_id}"
      ids.each do |id|
        remove(config, id)
        # Use 'feeds.remove' instead of 'delete' so the frontend only removes
        # the post from this specific list timeline rather than all timelines.
        # The standard 'delete' event calls deleteFromTimelines which purges
        # the status from every feed in the Redux store (home, public, etc.).
        redis.publish(channel, JSON.generate({ event: 'feeds.remove', payload: id.to_s }))
      end
    end

    private

    def overflow_strategy_for(config)
      step = config.steps_for('overflow_strategy').first
      klass = step ? OverflowStrategies::Base.registry[step.step_type] : nil
      (klass || OverflowStrategies::OldestFirst).new
    end
  end
end
