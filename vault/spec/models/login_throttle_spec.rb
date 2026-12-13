# frozen_string_literal: true

require "rails_helper"

RSpec.describe LoginThrottle do
  subject(:throttle) { described_class.new("192.0.2.1", store: store) }

  let(:store) { ActiveSupport::Cache::MemoryStore.new }

  it "allows the first attempt" do
    expect(throttle.allow_attempt?).to be(true)
  end

  it "allows attempts up to the limit" do
    (described_class::MAX_ATTEMPTS - 1).times { throttle.allow_attempt? }

    expect(throttle.allow_attempt?).to be(true)
  end

  it "refuses the attempt after the limit" do
    described_class::MAX_ATTEMPTS.times { throttle.allow_attempt? }

    expect(throttle.allow_attempt?).to be(false)
  end

  it "allows attempts again after a reset" do
    described_class::MAX_ATTEMPTS.times { throttle.allow_attempt? }
    throttle.reset

    expect(throttle.allow_attempt?).to be(true)
  end

  it "allows attempts again when the lockout has passed" do
    described_class::MAX_ATTEMPTS.times { throttle.allow_attempt? }

    travel_to(described_class::LOCKOUT.from_now + 1.second) do
      expect(throttle.allow_attempt?).to be(true)
    end
  end

  it "does not extend the lockout with later attempts" do
    described_class::MAX_ATTEMPTS.times { throttle.allow_attempt? }
    travel_to(10.minutes.from_now) { throttle.allow_attempt? }

    travel_to(described_class::LOCKOUT.from_now + 1.second) do
      expect(throttle.allow_attempt?).to be(true)
    end
  end

  it "counts each client address separately" do
    described_class::MAX_ATTEMPTS.times { throttle.allow_attempt? }

    expect(described_class.new("192.0.2.2", store: store).allow_attempt?).to be(true)
  end

  it "keeps its count in the store, so a new object sees it" do
    described_class::MAX_ATTEMPTS.times { throttle.allow_attempt? }

    expect(described_class.new("192.0.2.1", store: store).allow_attempt?).to be(false)
  end

  describe "IPv6 clients" do
    subject(:throttle) { described_class.new("2001:db8:1:2::1", store: store) }

    before { described_class::MAX_ATTEMPTS.times { throttle.allow_attempt? } }

    it "counts addresses in the same /64 network as one client" do
      expect(described_class.new("2001:db8:1:2:ffff::9", store: store).allow_attempt?).to be(false)
    end

    it "counts another /64 network separately" do
      expect(described_class.new("2001:db8:1:3::1", store: store).allow_attempt?).to be(true)
    end
  end

  it "counts an IPv4-mapped IPv6 address as its IPv4 address" do
    described_class::MAX_ATTEMPTS.times { throttle.allow_attempt? }

    expect(described_class.new("::ffff:192.0.2.1", store: store).allow_attempt?).to be(false)
  end

  it "still counts a value that is not an address" do
    odd = described_class.new("not-an-address", store: store)
    described_class::MAX_ATTEMPTS.times { odd.allow_attempt? }

    expect(described_class.new("not-an-address", store: store).allow_attempt?).to be(false)
  end
end
