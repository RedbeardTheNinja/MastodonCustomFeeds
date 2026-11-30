# frozen_string_literal: true

require 'rails_helper'

RSpec.describe CustomFeeds::FeedTypes::Base do
  let(:account) { Fabricate(:account) }
  let(:list)    { Fabricate(:list, account: account) }

  let(:staging_type) do
    Class.new(described_class) do
      def self.key = 'staging_test'
      def self.extra_phases = %w(staging_phase)

      def deliver(_config, _status) = 'staged'
    end
  end

  after { described_class.registry.delete('staging_test') }

  describe '.for' do
    it 'returns the standard handler by default' do
      expect(described_class.for('standard')).to be_a CustomFeeds::FeedTypes::Standard
    end

    it 'falls back to standard for unknown keys' do
      expect(described_class.for('nope')).to be_a CustomFeeds::FeedTypes::Standard
    end

    it 'returns a registered custom type' do
      staging_type.register!
      expect(described_class.for('staging_test')).to be_a staging_type
    end
  end

  describe 'CustomFeedConfig integration' do
    it 'rejects unregistered feed types' do
      config = CustomFeedConfig.new(account: account, list: list, feed_type: 'nope')
      expect(config).to_not be_valid
      expect(config.errors[:feed_type]).to be_present
    end

    it 'accepts registered feed types and exposes their extra phases' do
      staging_type.register!
      config = CustomFeedConfig.create!(account: account, list: list, feed_type: 'staging_test')

      expect(config.feed_type_handler).to be_a staging_type
      expect(CustomFeedStep.valid_phases).to include 'staging_phase'
      expect(config.custom_feed_steps.new(phase: 'staging_phase', step_type: 'x', position: 0)).to be_valid
    end
  end

  describe CustomFeeds::FeedTypes::Standard do
    it 'pushes into the feed' do
      config = CustomFeedConfig.create!(account: account, list: list)
      status = Fabricate(:status)

      expect(subject.deliver(config, status)).to eq 'pushed'
      expect(CustomFeeds::FeedManager.instance.redis.zscore(CustomFeeds::FeedManager.instance.key(list.id), status.id)).to be_present
    end
  end
end
