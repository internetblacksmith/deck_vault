# frozen_string_literal: true

class CardSetsController < ApplicationController
  include NotFoundResponse

  before_action :set_card_set, only: [ :show, :destroy ]

  def index
    # Pre-load downloaded sets with all related data (fast, from local DB)
    # Include cards and their collection_cards for owned_cards_count calculation
    @downloaded_sets = CardSet.includes(cards: :collection_card)

    # Create a map for O(1) lookups by code
    @downloaded_sets_map = @downloaded_sets.index_by(&:code)
    @library = Library.new(@downloaded_sets)

    # Available sets are now loaded async via JavaScript
  end

  def show
    @view_type = params[:view_type] || "table"

    # Every set under this one, however deep, with eager-loaded cards
    @child_sets = CardSet.includes(cards: :collection_card).where(id: @card_set.related_sets.map(&:id)).order(:name)

    # For binder view, use saved setting; for other views, use URL parameter
    if @view_type == "binder"
      @include_subsets = @card_set.include_subsets?
    else
      @include_subsets = params[:include_subsets] == "true"
    end

    # Group by set toggle (defaults to true when including subsets in grid/table view)
    @group_by_set = if params[:group_by_set].present?
                      params[:group_by_set] == "true"
    else
                      @include_subsets && %w[grid table].include?(@view_type)
    end

    # Include cards from child sets if requested (for any view type)
    if @include_subsets && @child_sets.any?
      # Get all set IDs (parent + children)
      all_set_ids = [ @card_set.id ] + @child_sets.map(&:id)

      # Load all cards from parent and child sets, grouped by set
      @cards = Card.includes(:collection_card, :card_set)
                   .where(card_set_id: all_set_ids)
                   .order(Arel.sql("card_set_id, CAST(SUBSTR(collector_number, 1, LENGTH(collector_number) - LENGTH(LTRIM(collector_number, '0123456789'))) AS INTEGER), collector_number"))

      # Group cards by their set for display (only if group_by_set is enabled)
      @cards_by_set = @group_by_set ? @cards.group_by(&:card_set) : nil
    else
      # Pre-load cards with collection card data, sorted by collector number
      @cards = @card_set.cards.includes(:collection_card).order(
        Arel.sql("CAST(SUBSTR(collector_number, 1, LENGTH(collector_number) - LENGTH(LTRIM(collector_number, '0123456789'))) AS INTEGER), collector_number")
      )
      @cards_by_set = nil
    end

    # Loaded here, once, because the view walks the cards several times
    @cards_array = @cards.to_a

    @binder_layout = BinderLayout.new(@card_set, @cards_array, include_subsets: @include_subsets) if @view_type == "binder"

    @main_stats = CollectionStats.new(@card_set.cards.includes(:collection_card))
    @child_set_stats = @child_sets.map { |child_set| [ child_set, CollectionStats.new(child_set.cards) ] }
    @related_stats = @child_set_stats.sum(CollectionStats.new([])) { |_child_set, stats| stats }
    @combined_stats = @main_stats + @related_stats
  end

  # Downloads a set, and the sets related to it, from Scryfall
  def create
    set_code = CardSet.normalize_value_for(:code, params[:set_code].to_s)

    # Check how many child sets exist before download
    child_codes = Scryfall::Catalog.new.descendant_codes(set_code)

    # Start download (includes children by default)
    card_set = CardSet.import_from_scryfall(set_code)

    if card_set
      card_set.mark_downloading

      message = "Set download started!"
      message += " Including #{child_codes.count} related sets." if child_codes.any?
      message += " Images will be downloaded in the background..."

      redirect_to card_set_path(card_set), notice: message
    else
      redirect_to card_sets_path, alert: "Failed to download set"
    end
  end

  def destroy
    set_name = @card_set.name
    # Eager load cards and collection_cards to avoid strict loading violation when dependent: :destroy runs
    card_set = CardSet.includes(cards: :collection_card).find(@card_set.id)
    card_set.destroy

    respond_to do |format|
      format.json { render json: { success: true, message: "#{set_name} has been deleted" } }
      format.html { redirect_to card_sets_path, notice: "#{set_name} has been deleted" }
    end
  end

  private

  def set_card_set
    @card_set = CardSet.find(params[:id])
  end
end
