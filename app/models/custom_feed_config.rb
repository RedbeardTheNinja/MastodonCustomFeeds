# frozen_string_literal: true

class CustomFeedConfig < ApplicationRecord
  belongs_to :account
  belongs_to :list

  has_many :custom_feed_steps, dependent: :destroy

  after_destroy :cleanup_redis_keys

  validates :list_id, uniqueness: true

  scope :enabled, -> { where(enabled: true) }

  # Returns steps for a given phase, ordered by position.
  # @param [String] phase one of 'source', 'filter', 'removal_strategy', 'overflow_strategy'
  # @return [ActiveRecord::Relation<CustomFeedStep>]
  def steps_for(phase)
    custom_feed_steps.where(phase: phase).order(:position)
  end

  private

  def cleanup_redis_keys
    CustomFeeds::FeedManager.instance.delete_feed(list_id)
  end
end
