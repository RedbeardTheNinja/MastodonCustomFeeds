# frozen_string_literal: true

class CustomFeedStep < ApplicationRecord
  VALID_PHASES = %w(source filter removal_strategy overflow_strategy).freeze

  belongs_to :custom_feed_config
  has_many :custom_feed_pull_cursors, dependent: :destroy

  validates :phase,     presence: true, inclusion: { in: VALID_PHASES }
  validates :step_type, presence: true
  validates :position,  presence: true, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
end
