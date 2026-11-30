# frozen_string_literal: true

require 'rails_helper'
require 'mastodon_custom_feeds/prometheus_collector'

RSpec.describe MastodonCustomFeeds::PrometheusCollector do
  subject { described_class.new }

  it 'counts inserts by feed type and result' do
    2.times { subject.collect('metric' => 'insert', 'feed_type' => 'standard', 'result' => 'pushed') }

    counter = subject.metrics.find { |m| m.name == 'custom_feed_inserts_total' }
    expect(counter.to_h).to eq({ 'feed_type' => 'standard', 'result' => 'pushed' } => 2)
  end

  it 'ignores unknown metrics' do
    subject.collect('metric' => 'something_else')
    expect(subject.metrics.sum { |m| m.to_h.size }).to eq 0
  end
end
