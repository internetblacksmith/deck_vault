# frozen_string_literal: true

require "rails_helper"

RSpec.describe BinderLayout do
  subject(:layout) { described_class.new(card_set, cards) }

  let(:card_set) { create(:card_set, binder_rows: 1, binder_columns: 2, binder_pages_per_binder: nil) }
  let(:cards) { Card.includes(:collection_card).where(card_set: card_set).to_a }

  def add_cards(count, set: card_set)
    count.times { |i| create(:card, card_set: set, collector_number: (i + 1).to_s, name: "Card #{format('%02d', count - i)}") }
  end

  def numbers(page_cards) = page_cards.map(&:collector_number)

  describe "settings" do
    it "reads rows, columns and sorting from the set" do
      card_set.update!(binder_sort_field: "name", binder_sort_direction: "desc")

      expect(layout).to have_attributes(rows: 1, columns: 2, cards_per_page: 2, sort_field: "name", sort_direction: "desc")
    end

    it "falls back to a 3 by 3 page sorted by number" do
      card_set.update!(binder_rows: nil, binder_columns: nil, binder_sort_field: nil, binder_sort_direction: nil)

      expect(layout).to have_attributes(rows: 3, columns: 3, cards_per_page: 9, sort_field: "number", sort_direction: "asc")
    end
  end

  describe "sorting" do
    before { add_cards(3) }

    it "sorts by collector number by default" do
      expect(numbers(layout.sorted_cards)).to eq(%w[1 2 3])
    end

    it "sorts by the set's sort field" do
      card_set.update!(binder_sort_field: "name")

      expect(numbers(layout.sorted_cards)).to eq(%w[3 2 1])
    end

    it "reverses the order for a descending direction" do
      card_set.update!(binder_sort_direction: "desc")

      expect(numbers(layout.sorted_cards)).to eq(%w[3 2 1])
    end

    it "keeps the main set first and each subset together when subsets are included" do
      subset = create(:card_set, parent_set_code: card_set.code)
      add_cards(2, set: subset)
      all_cards = Card.includes(:collection_card).where(card_set: [ card_set, subset ]).to_a

      sorted = described_class.new(card_set, all_cards, include_subsets: true).sorted_cards

      expect(sorted.map(&:card_set_id)).to eq([ card_set.id ] * 3 + [ subset.id ] * 2)
    end
  end

  describe "pages and spreads" do
    before { add_cards(7) }

    it "fills pages in order" do
      expect(layout.pages.map { |page| numbers(page) }).to eq([ %w[1 2], %w[3 4], %w[5 6], %w[7] ])
    end

    it "puts page 1 next to the cover and pairs the rest" do
      expect(layout.first_page).to include(type: :cards, page_num: 1, binder: 1)
      expect(layout.spread_pages.map { |spread| spread.map { |page| page[:page_num] } }).to eq([ [ 2, 3 ], [ 4 ] ])
      expect(layout.total_spreads).to eq(3)
    end

    it "starts a new binder after the page limit" do
      card_set.update!(binder_pages_per_binder: 2)

      sequence = [ layout.first_page, *layout.spread_pages.flatten ].map { |page| [ page[:type], page[:page_num], page[:binder] ] }

      expect(sequence).to eq([
        [ :cards, 1, 1 ], [ :cards, 2, 1 ], [ :binder_end, nil, 1 ], [ :binder_start, nil, 2 ],
        [ :cards, 3, 2 ], [ :cards, 4, 2 ]
      ])
    end

    it "does not add a break after the very last page" do
      card_set.update!(binder_pages_per_binder: 4)

      expect(layout.spread_pages.flatten.map { |page| page[:type] }).to all(eq(:cards))
    end

    it "treats a zero page limit as no limit" do
      card_set.update!(binder_pages_per_binder: 0)

      expect(layout.spread_pages.flatten.map { |page| page[:binder] }).to all(eq(1))
    end
  end

  it "has no first page without cards" do
    expect(layout).to have_attributes(first_page: nil, spread_pages: [], total_spreads: 1)
  end

  it "counts the cards waiting to be placed" do
    add_cards(1)
    waiting = create(:card, card_set: card_set, collector_number: "9")
    create(:collection_card, card: waiting, quantity: 1, needs_placement_at: Time.current)

    expect(layout.needs_placement_count).to eq(1)
  end
end
