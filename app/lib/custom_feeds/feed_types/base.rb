# frozen_string_literal: true

module CustomFeeds
  module FeedTypes
    # A feed type decides what happens to a candidate status once it has passed
    # a config's sources and filters. The gem ships `standard` (push straight
    # into the feed). Host apps can register their own types, for example one
    # that stages candidates for later scoring.
    #
    #   class MyType < CustomFeeds::FeedTypes::Base
    #     def self.key = 'my_type'
    #     def self.extra_phases = %w(my_phase)
    #     def deliver(config, status) = ...
    #   end
    #   MyType.register!   # call from a config.to_prepare block
    class Base
      include CustomFeeds::Registerable

      # Additional CustomFeedStep phases this feed type accepts, beyond the
      # gem's built-in phases.
      # @return [Array<String>]
      def self.extra_phases
        []
      end

      # @param [String, nil] key
      # @return [CustomFeeds::FeedTypes::Base]
      def self.for(key)
        (registry[key.to_s] || registry.fetch(Standard.key)).new
      end

      # Handle a status that passed the pipeline.
      # @param [CustomFeedConfig] config
      # @param [Status] status
      # @return [String] outcome label recorded in metrics (e.g. 'pushed')
      def deliver(config, status)
        raise NotImplementedError
      end

      # Remove any Redis keys this feed type owns. Called when a config is destroyed.
      # @param [Integer] list_id
      # @return [void]
      def cleanup(list_id); end
    end
  end
end
