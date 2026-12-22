# frozen_string_literal: true

# Arranges the cards of a set into the pages and two-page spreads of a
# physical binder, using the set's binder settings.
#
# A page is a hash: { type: :cards, cards:, page_num:, binder:, progress: }. Page 1 sits
# alone on the right of the cover spread; the pages after it are paired into
# spreads. When the set has a pages-per-binder limit, a :binder_end and a
# :binder_start marker are placed after the last page of each full binder, so
# the next binder starts on a new spread.
class BinderLayout
  DEFAULT_ROWS = 3
  DEFAULT_COLUMNS = 3

  # How many of a group of cards are owned
  class Progress
    attr_reader :total, :owned

    def initialize(cards)
      @total = cards.size
      @owned = cards.count(&:owned?)
    end

    # :complete, :partial or :empty
    def status
      return :empty if owned.zero?

      owned == total ? :complete : :partial
    end

    def complete? = status == :complete

    def percent(precision = 0)
      total.zero? ? 0 : (owned.to_f / total * 100).round(precision)
    end
  end

  PageTab = Struct.new(:page_num, :binder, :progress, :spread_index, :starts_binder, :needs_placement_count, keyword_init: true)

  BinderTab = Struct.new(:number, :first_page, :last_page, :spread_index, :needs_placement_count, keyword_init: true)

  def initialize(card_set, cards, include_subsets: false)
    @card_set = card_set
    @cards = cards.to_a
    @include_subsets = include_subsets
  end

  def rows = @card_set.binder_rows || DEFAULT_ROWS
  def columns = @card_set.binder_columns || DEFAULT_COLUMNS
  def cards_per_page = rows * columns
  def sort_field = @card_set.binder_sort_field || "number"
  def sort_direction = @card_set.binder_sort_direction || "asc"

  # nil means one binder of any size
  def pages_per_binder = @card_set.binder_pages_per_binder

  def sorted_cards
    @sorted_cards ||= begin
      sorted = @cards.sort_by { |card| sort_key(card) }
      sort_direction == "desc" ? sorted.reverse : sorted
    end
  end

  # The cards of each page, in page order
  def pages
    @pages ||= sorted_cards.each_slice(cards_per_page).to_a
  end

  # Page 1, shown next to the cover; nil when there are no cards
  def first_page
    numbered_pages.first
  end

  # The pages after the first, two per spread
  def spread_pages
    @spread_pages ||= numbered_pages.drop(1).each_slice(2).to_a
  end

  # Spreads including the cover spread
  def total_spreads = spread_pages.size + 1

  def needs_placement_count = waiting_for_placement(sorted_cards)

  # How many binders the pages fill
  def total_binders
    limited? ? ((pages.size - 1) / pages_per_binder) + 1 : 1
  end

  # Ownership of every card in the binder, for the cover
  def progress = @progress ||= Progress.new(sorted_cards)

  # Copies owned across the binder, counting duplicates
  def regular_copies = sorted_cards.sum { |card| card.collection_card&.quantity.to_i }
  def foil_copies = sorted_cards.sum { |card| card.collection_card&.foil_quantity.to_i }

  # One entry per page for the row of page buttons: its number, binder,
  # ownership, the spread that shows it and how many of its cards are still
  # to be put in the real binder
  def page_tabs
    @page_tabs ||= numbered_pages.select { |page| page[:type] == :cards }.map do |page|
      PageTab.new(
        page_num: page[:page_num],
        binder: page[:binder],
        progress: page[:progress],
        spread_index: spread_index_of(page[:page_num]),
        starts_binder: limited? && page[:page_num] > 1 && ((page[:page_num] - 1) % pages_per_binder).zero?,
        needs_placement_count: waiting_for_placement(page[:cards])
      )
    end
  end

  # One entry per physical binder: its pages, the spread it opens on and how
  # many of its cards are still to be placed
  def binder_tabs
    page_tabs.group_by(&:binder).map do |number, tabs|
      BinderTab.new(
        number: number,
        first_page: tabs.first.page_num,
        last_page: tabs.last.page_num,
        spread_index: tabs.first.spread_index,
        needs_placement_count: tabs.sum(&:needs_placement_count)
      )
    end
  end

  # Index of the spread a page is on; the cover spread, with page 1, is 0
  def spread_index_of(page_num)
    return 0 if page_num == 1

    spread_pages.index { |spread| spread.any? { |page| page[:page_num] == page_num } } + 1
  end

  private

  def limited? = pages_per_binder.present? && pages_per_binder.positive?

  def waiting_for_placement(cards)
    cards.count { |card| card.collection_card&.needs_placement? }
  end

  # With subsets, the main set comes first, then every set under it in
  # binder order, and each set stays together
  def sort_key(card)
    value = card.sort_value(sort_field)
    return value unless @include_subsets

    [ set_rank.fetch(card.card_set_id, set_rank.size), value ]
  end

  def set_rank
    @set_rank ||= [ @card_set.id, *@card_set.related_sets.map(&:id) ].each_with_index.to_h
  end

  def numbered_pages
    @numbered_pages ||= pages.each_with_index.flat_map do |cards, index|
      page_num = index + 1
      binder = limited? ? (index / pages_per_binder) + 1 : 1
      page = { type: :cards, cards: cards, page_num: page_num, binder: binder, progress: Progress.new(cards) }

      last_of_full_binder = limited? && (page_num % pages_per_binder).zero? && page_num < pages.size
      next [ page ] unless last_of_full_binder

      [ page, { type: :binder_end, binder: binder }, { type: :binder_start, binder: binder + 1 } ]
    end
  end
end
