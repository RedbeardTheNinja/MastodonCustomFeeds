# frozen_string_literal: true

require 'rails_helper'

RSpec.describe CustomFeeds::Interactions do
  let(:received) { [] }

  before { described_class.subscribe(:spec_listener) { |*args| received << args } }
  after  { described_class.unsubscribe(:spec_listener) }

  it 'publishes favourites with the original status id' do
    account = Fabricate(:account, domain: nil)
    status  = Fabricate(:status)
    reblog  = Fabricate(:status, reblog: status)

    Favourite.create!(account: account, status: reblog)

    expect(received).to include(['favourite', status.id, account.id])
  end

  it 'publishes local reblogs and replies' do
    account = Fabricate(:account, domain: nil)
    target  = Fabricate(:status)

    Fabricate(:status, account: account, reblog: target)
    Fabricate(:status, account: account, thread: target)

    expect(received).to include(['reblog', target.id, account.id], ['reply', target.id, account.id])
  end

  it 'replaces a subscriber registered under the same name' do
    described_class.subscribe(:spec_listener) { |*| received << :replaced }
    described_class.publish('favourite', 1, 2)

    expect(received).to eq [:replaced]
  end

  it 'keeps going when a subscriber raises' do
    described_class.subscribe(:spec_failing) { raise 'boom' }
    described_class.publish('favourite', 1, 2)

    expect(received).to eq [['favourite', 1, 2]]
  ensure
    described_class.unsubscribe(:spec_failing)
  end
end
