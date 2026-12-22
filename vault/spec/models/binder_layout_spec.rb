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

  it "puts related sets in their binder order after the main set" do
    add_cards(1)
    first_child = create(:card_set, parent_set_code: card_set.code)
    second_child = create(:card_set, parent_set_code: card_set.code)
    add_cards(1, set: first_child)
    add_cards(1, set: second_child)
    all_cards = Card.includes(:collection_card).where(card_set: [ card_set, first_child, second_child ]).to_a
    order = -> { described_class.new(card_set, all_cards, include_subsets: true).sorted_cards.map(&:card_set_id) }

    expect(order.call).to eq([ card_set.id, first_child.id, second_child.id ])

    second_child.move_in_binder(:up)

    expect(order.call).to eq([ card_set.id, second_child.id, first_child.id ])
  end

  it "includes the sets under a related set, right after it" do
    add_cards(1)
    first_child = create(:card_set, parent_set_code: card_set.code)
    second_child = create(:card_set, parent_set_code: card_set.code)
    grandchild = create(:card_set, parent_set_code: first_child.code)
    [ first_child, second_child, grandchild ].each { |set| add_cards(1, set: set) }
    all_cards = Card.includes(:collection_card).where(card_set: [ card_set, first_child, second_child, grandchild ]).to_a

    order = described_class.new(card_set, all_cards, include_subsets: true).sorted_cards.map(&:card_set_id)

    expect(order).to eq([ card_set.id, first_child.id, grandchild.id, second_child.id ])
  end

  it "counts the cards waiting to be placed on each page" do
    add_cards(10)
    Card.includes(:card_set).where(card_set: card_set, collector_number: %w[1 2 10]).each do |card|
      create(:collection_card, card: card, quantity: 1, needs_placement_at: Time.current)
    end

    expect(layout.page_tabs.map(&:needs_placement_count)).to eq([ 2, 0, 0, 0, 1 ])
  end

  describe "ownership" do
    before do
      add_cards(3)
      first, second, = Card.includes(:card_set).where(card_set: card_set).order(:collector_number).to_a
      create(:collection_card, card: first, quantity: 2, foil_quantity: 0)
      create(:collection_card, card: second, quantity: 0, foil_quantity: 3)
    end

    it "counts owned cards and copies across the binder" do
      expect(layout.progress).to have_attributes(total: 3, owned: 2, status: :partial)
      expect(layout.progress.percent(1)).to eq(66.7)
      expect(layout).to have_attributes(regular_copies: 2, foil_copies: 3)
    end

    it "gives each page its own progress" do
      statuses = layout.page_tabs.map { |tab| [ tab.page_num, tab.progress.status, tab.progress.percent ] }

      expect(statuses).to eq([ [ 1, :complete, 100 ], [ 2, :empty, 0 ] ])
    end

    it "calls a page with no cards empty, not complete" do
      expect(described_class::Progress.new([])).to have_attributes(status: :empty, percent: 0)
    end
  end

  describe "#binder_tabs" do
    it "gives each binder its pages, its first spread and its cards to place" do
      card_set.update!(binder_pages_per_binder: 2)
      add_cards(10)
      Card.includes(:card_set).where(card_set: card_set, collector_number: %w[5 6 7]).each do |card|
        create(:collection_card, card: card, quantity: 1, needs_placement_at: Time.current)
      end

      binders = layout.binder_tabs.map { |binder| [ binder.number, binder.first_page, binder.last_page, binder.needs_placement_count ] }

      expect(binders).to eq([ [ 1, 1, 2, 0 ], [ 2, 3, 4, 3 ], [ 3, 5, 5, 0 ] ])
      expect(layout.binder_tabs.map(&:spread_index)).to eq(layout.page_tabs.select { |tab| tab.page_num.odd? }.map(&:spread_index))
    end

    it "is one binder when there is no limit" do
      add_cards(4)

      expect(layout.binder_tabs.map(&:number)).to eq([ 1 ])
    end
  end

  describe "#page_tabs" do
    it "puts page 1 on the cover spread and pairs the pages after it" do
      add_cards(10)

      expect(layout.page_tabs.map(&:spread_index)).to eq([ 0, 1, 1, 2, 2 ])
      expect(layout.page_tabs.map(&:starts_binder)).to all(be(false))
      expect(layout.total_binders).to eq(1)
    end

    it "points each page at the spread that shows it when binders hold an odd number of pages" do
      card_set.update!(binder_pages_per_binder: 3)
      add_cards(14)

      shown_on = layout.page_tabs.to_h do |tab|
        spread = tab.spread_index.zero? ? [ layout.first_page ] : layout.spread_pages[tab.spread_index - 1]
        [ tab.page_num, spread.any? { |page| page[:page_num] == tab.page_num } ]
      end

      expect(shown_on.values).to all(be(true))
      expect(layout.page_tabs.map(&:spread_index)).to eq([ 0, 1, 1, 3, 3, 4, 5 ])
      expect(layout.page_tabs.map(&:binder)).to eq([ 1, 1, 1, 2, 2, 2, 3 ])
      expect(layout.page_tabs.select(&:starts_binder).map(&:page_num)).to eq([ 4, 7 ])
      expect(layout.total_binders).to eq(3)
    end
  end
end
