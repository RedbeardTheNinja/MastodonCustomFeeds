# frozen_string_literal: true

module CustomFeeds
  # Lets host apps react to the interactions the gem already listens for
  # (a local account favouriting, reblogging or replying to a status) without
  # adding their own callbacks to Mastodon models.
  #
  #   CustomFeeds::Interactions.subscribe(:my_listener) do |interaction_type, status_id, account_id|
  #     MyWorker.perform_async(interaction_type, status_id, account_id)
  #   end
  #
  # Subscribers are keyed by name, so re-subscribing from a to_prepare block
  # on code reload replaces the listener instead of adding a duplicate.
  # status_id is always the original status (never a reblog).
  module Interactions
    @subscribers = {}

    class << self
      # @param [Symbol, String] name
      # @yieldparam [String]  interaction_type 'favourite' | 'reblog' | 'reply'
      # @yieldparam [Integer] status_id
      # @yieldparam [Integer] account_id
      def subscribe(name, &block)
        @subscribers[name.to_sym] = block
      end

      def unsubscribe(name)
        @subscribers.delete(name.to_sym)
      end

      # Called by the gem's model concerns after commit.
      def publish(interaction_type, status_id, account_id)
        @subscribers.each_value do |listener|
          listener.call(interaction_type, status_id, account_id)
        rescue => e
          Rails.logger.error("CustomFeeds::Interactions: subscriber failed: #{e.class}: #{e.message}")
        end
      end
    end
  end
end
