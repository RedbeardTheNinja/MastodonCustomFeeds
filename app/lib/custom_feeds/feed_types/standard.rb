# frozen_string_literal: true

module CustomFeeds
  module FeedTypes
    # Default feed type: statuses that pass the pipeline go straight into the feed.
    class Standard < Base
      def self.key
        'standard'
      end

      def deliver(config, status)
        CustomFeeds::FeedManager.instance.push_and_stream(config, status)
        'pushed'
      end
    end
  end
end
