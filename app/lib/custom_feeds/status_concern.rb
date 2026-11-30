# frozen_string_literal: true

module CustomFeeds
  module StatusConcern
    extend ActiveSupport::Concern

    included do
      after_create_commit :enqueue_custom_feed_remove_if_interaction
    end

    # Returns the original status, resolving through any reblog chain.
    # Consistent helper used throughout the custom feeds pipeline.
    # @return [Status]
    def original_status
      reblog? ? reblog : self
    end

    private

    def enqueue_custom_feed_remove_if_interaction
      return unless account.local?

      interaction_type, target_id =
        if reblog? then ['reblog', reblog_of_id]
        elsif reply? then ['reply', in_reply_to_id]
        end
      return unless interaction_type

      CustomFeeds::FeedRemoveWorker.perform_async(target_id, account_id, interaction_type)
      CustomFeeds::Interactions.publish(interaction_type, target_id, account_id)
    end
  end
end
