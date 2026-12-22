# frozen_string_literal: true

class CardSet < ApplicationRecord
  include ScryfallImport

  has_many :cards, dependent: :destroy

  # Parent/child set relationships
  belongs_to :parent_set, class_name: "CardSet", primary_key: "code", foreign_key: "parent_set_code", optional: true
  has_many :child_sets, class_name: "CardSet", primary_key: "code", foreign_key: "parent_set_code"

  # Rows and columns a binder page can have
  BINDER_GRID_SIZES = (1..6)

  # A set code as Scryfall writes it: lower-case letters and digits
  CODE_FORMAT = /\A[a-z0-9]+\z/

  # A code typed in capitals or with spaces around it is the same set
  normalizes :code, :parent_set_code, with: ->(code) { code.to_s.strip.downcase.presence }

  validates :code, :name, presence: true
  validates :code, uniqueness: true, format: { with: CODE_FORMAT, allow_blank: true }
  validates :binder_rows, :binder_columns, inclusion: { in: BINDER_GRID_SIZES }, allow_nil: true
  validates :binder_pages_per_binder, numericality: { only_integer: true, greater_than_or_equal_to: 0 }, allow_nil: true

  # Enable Turbo Streams broadcasting for this model
  # Note: We handle broadcasts manually in DownloadCardImagesJob to pass total_cards
  broadcasts_to ->(card_set) { "card_set_#{card_set.id}_progress" },
                target: ->(card_set) { "progress-#{card_set.id}" },
                partial: "card_sets/images_stats_card"

  enum :download_status, { pending: "pending", downloading: "downloading", completed: "completed", failed: "failed" }

  # Marks every card of the set as placed in the binder, including the
  # subsets shown with it. Returns how many markers were cleared.
  def clear_placement_markers
    set_ids = include_subsets? ? [ id, *child_sets.ids ] : [ id ]

    CollectionCard.needs_placement
                  .where(card_id: Card.where(card_set_id: set_ids).select(:id))
                  .update_all(needs_placement_at: nil)
  end

  def download_progress_percentage
    return 0 if card_count.blank? || card_count.zero?
    (images_downloaded.to_f / card_count * 100).round(2)
  end

  def all_images_downloaded?
    images_downloaded >= card_count
  end

  # Optimize collection card counts when cards are already loaded
  def cards_count
    if cards.loaded?
      cards.size
    else
      cards.count
    end
  end

  # Cards that were imported and are not in the real binder yet
  def needs_placement_count
    if cards.loaded? && cards.all? { |c| c.association(:collection_card).loaded? }
      cards.count { |card| card.collection_card&.needs_placement? }
    else
      CollectionCard.needs_placement.where(card_id: cards.select(:id)).count
    end
  end

  def owned_cards_count
    if cards.loaded? && cards.all? { |c| c.association(:collection_card).loaded? }
      # Use in-memory count when both cards and collection_cards are preloaded
      cards.count(&:owned?)
    else
      # Fall back to database query
      cards.joins(:collection_card).where("collection_cards.quantity > 0 OR collection_cards.foil_quantity > 0").distinct.count
    end
  end
end
