# frozen_string_literal: true

require "rails_helper"

RSpec.describe CollectionStats do
  subject(:stats) { described_class.new(cards) }

  let(:card_set) { create(:card_set) }
  let(:cards) { Card.includes(:collection_card).where(card_set: card_set).order(:collector_number).to_a }

  before do
    both = create(:card, card_set: card_set, collector_number: "1", image_path: "card_images/1.jpg")
    create(:collection_card, card: both, quantity: 1, foil_quantity: 2)
    regular = create(:card, :nonfoil_only, card_set: card_set, collector_number: "2", image_path: "card_images/2.jpg")
    create(:collection_card, card: regular, quantity: 3, foil_quantity: 0)
    foil = create(:card, :foil_only, card_set: card_set, collector_number: "3")
    create(:collection_card, card: foil, quantity: 0, foil_quantity: 0)
    create(:card, card_set: card_set, collector_number: "4")
  end

  it "counts all cards and the owned ones" do
    expect(stats).to have_attributes(total: 4, owned: 2, completion: 50.0)
  end

  it "counts cards that exist as regular cards" do
    expect(stats).to have_attributes(normal_total: 3, normal_owned: 2, normal_completion: 66.7)
  end

  it "counts cards that exist as foil cards" do
    expect(stats).to have_attributes(foil_total: 3, foil_owned: 1, foil_completion: 33.3)
  end

  it "counts downloaded images" do
    expect(stats).to have_attributes(images_downloaded: 2, images_completion: 50.0)
  end

  it "reports zero completion for no cards" do
    empty = described_class.new([])

    expect(empty).to have_attributes(total: 0, completion: 0, normal_completion: 0, foil_completion: 0, images_completion: 0)
  end

  it "adds up with another group of cards" do
    other_set = create(:card_set)
    extra = create(:card, card_set: other_set)
    create(:collection_card, card: extra, quantity: 1)
    other = described_class.new(Card.includes(:collection_card).where(card_set: other_set))

    expect(stats + other).to have_attributes(total: 5, owned: 3, completion: 60.0)
  end
end
