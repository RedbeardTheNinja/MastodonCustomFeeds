# frozen_string_literal: true

class CustomFeedConfig < ApplicationRecord
  belongs_to :account
  belongs_to :list

  has_many :custom_feed_steps, dependent: :destroy

  after_destroy :cleanup_redis_keys

  validates :list_id, uniqueness: true
  validate :feed_type_registered

  scope :enabled, -> { where(enabled: true) }
  scope :of_type, ->(key) { where(feed_type: key.to_s) }

  # Returns steps for a given phase, ordered by position.
  # @param [String] phase one of 'source', 'filter', 'removal_strategy', 'overflow_strategy'
  # @return [ActiveRecord::Relation<CustomFeedStep>]
  def steps_for(phase)
    custom_feed_steps.where(phase: phase).order(:position)
  end

  # The registered handler for this config's feed_type.
  # @return [CustomFeeds::FeedTypes::Base]
  def feed_type_handler
    CustomFeeds::FeedTypes::Base.for(feed_type)
  end

  private

  def feed_type_registered
    return if CustomFeeds::FeedTypes::Base.registry.key?(feed_type.to_s)

    errors.add(:feed_type, :inclusion, value: feed_type)
  end

  def cleanup_redis_keys
    CustomFeeds::FeedManager.instance.delete_feed(list_id)
    feed_type_handler.cleanup(list_id)
  end
end
