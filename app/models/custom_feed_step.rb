# frozen_string_literal: true

class CustomFeedStep < ApplicationRecord
  BUILT_IN_PHASES = %w(source filter removal_strategy overflow_strategy).freeze

  # Built-in phases plus any phases contributed by registered feed types.
  # @return [Array<String>]
  def self.valid_phases
    BUILT_IN_PHASES + CustomFeeds::FeedTypes::Base.registry.values.flat_map(&:extra_phases)
  end

  belongs_to :custom_feed_config
  has_many :custom_feed_pull_cursors, dependent: :destroy

  validates :phase,     presence: true, inclusion: { in: ->(_) { valid_phases } }
  validates :step_type, presence: true
  validates :position,  presence: true, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
end
