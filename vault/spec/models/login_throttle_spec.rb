# frozen_string_literal: true

require "rails_helper"

RSpec.describe LoginThrottle do
  subject(:throttle) { described_class.new("192.0.2.1", store: store) }

  let(:store) { ActiveSupport::Cache::MemoryStore.new }

  it "is not locked before any failure" do
    expect(throttle).not_to be_locked
  end

  it "stays unlocked below the limit" do
    (described_class::MAX_ATTEMPTS - 1).times { throttle.record_failure }

    expect(throttle).not_to be_locked
  end

  it "locks at the limit" do
    described_class::MAX_ATTEMPTS.times { throttle.record_failure }

    expect(throttle).to be_locked
  end

  it "unlocks after a reset" do
    described_class::MAX_ATTEMPTS.times { throttle.record_failure }
    throttle.reset

    expect(throttle).not_to be_locked
  end

  it "unlocks when the lockout has passed" do
    described_class::MAX_ATTEMPTS.times { throttle.record_failure }

    travel_to(described_class::LOCKOUT.from_now + 1.second) do
      expect(throttle).not_to be_locked
    end
  end

  it "does not extend the lockout with later failures" do
    described_class::MAX_ATTEMPTS.times { throttle.record_failure }
    travel_to(10.minutes.from_now) { throttle.record_failure }

    travel_to(described_class::LOCKOUT.from_now + 1.second) do
      expect(throttle).not_to be_locked
    end
  end

  it "counts each client address separately" do
    described_class::MAX_ATTEMPTS.times { throttle.record_failure }

    expect(described_class.new("192.0.2.2", store: store)).not_to be_locked
  end

  it "keeps its count in the store, so a new object sees it" do
    described_class::MAX_ATTEMPTS.times { throttle.record_failure }

    expect(described_class.new("192.0.2.1", store: store)).to be_locked
  end
end
