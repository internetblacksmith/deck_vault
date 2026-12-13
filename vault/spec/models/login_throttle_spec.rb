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

  describe "IPv6 clients" do
    subject(:throttle) { described_class.new("2001:db8:1:2::1", store: store) }

    before { described_class::MAX_ATTEMPTS.times { throttle.record_failure } }

    it "counts addresses in the same /64 network as one client" do
      expect(described_class.new("2001:db8:1:2:ffff::9", store: store)).to be_locked
    end

    it "counts another /64 network separately" do
      expect(described_class.new("2001:db8:1:3::1", store: store)).not_to be_locked
    end
  end

  it "counts an IPv4-mapped IPv6 address as its IPv4 address" do
    described_class::MAX_ATTEMPTS.times { throttle.record_failure }

    expect(described_class.new("::ffff:192.0.2.1", store: store)).to be_locked
  end

  it "still counts a value that is not an address" do
    odd = described_class.new("not-an-address", store: store)
    described_class::MAX_ATTEMPTS.times { odd.record_failure }

    expect(described_class.new("not-an-address", store: store)).to be_locked
  end
end
