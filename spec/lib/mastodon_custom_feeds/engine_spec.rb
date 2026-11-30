# frozen_string_literal: true

require 'rails_helper'

RSpec.describe MastodonCustomFeeds::Engine do
  it 'routes the API and web app paths' do
    expect(Rails.application.routes.recognize_path('/api/v1/custom_feeds', method: :get))
      .to include(controller: 'api/v1/custom_feeds', action: 'index')
    expect(Rails.application.routes.recognize_path('/custom_feeds', method: :get))
      .to include(controller: 'home', action: 'index')
  end

  it 'schedules its recurring workers' do
    expect(described_class::SIDEKIQ_SCHEDULE.values.pluck('class')).to contain_exactly(
      'CustomFeeds::SchedulePullSourcesWorker',
      'CustomFeeds::TimeBasedRemovalWorker',
      'CustomFeeds::StatsCollectorWorker'
    )
    described_class::SIDEKIQ_SCHEDULE.each_value { |job| expect(job['class'].constantize).to be < Object }
  end
end
