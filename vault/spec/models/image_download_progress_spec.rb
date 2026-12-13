# frozen_string_literal: true

require "rails_helper"

RSpec.describe ImageDownloadProgress do
  subject(:progress) { described_class.new(card_set) }

  let(:card_set) { create(:card_set, download_status: :downloading) }
  let(:queue) { instance_double(Sidekiq::Queue, size: 1) }

  before do
    create(:card, card_set: card_set, image_path: "card_images/a.jpg")
    create(:card, card_set: card_set, image_path: nil)
    create(:card, card_set: card_set, image_path: nil)
    allow(Sidekiq::Queue).to receive(:new).and_return(queue)
  end

  it "counts the cards with and without an image" do
    expect(progress).to have_attributes(total: 3, downloaded: 1, missing: 2, percent: 33.3)
  end

  it "counts against the total it is given" do
    expect(described_class.new(card_set, total: 4)).to have_attributes(total: 4, downloaded: 1, percent: 25.0)
  end

  it "is 0 percent for a set with no cards" do
    expect(described_class.new(create(:card_set)).percent).to eq(0)
  end

  describe "#downloading?" do
    it "is true while the set is downloading and jobs are queued" do
      expect(progress).to be_downloading
    end

    it "is false when no job is queued" do
      allow(queue).to receive(:size).and_return(0)

      expect(progress).not_to be_downloading
    end

    it "is false when the set is not marked as downloading" do
      card_set.update!(download_status: :completed)

      expect(progress).not_to be_downloading
    end

    it "is false when Redis cannot be reached" do
      allow(queue).to receive(:size).and_raise(RedisClient::CannotConnectError)

      expect(progress).not_to be_downloading
    end
  end
end
