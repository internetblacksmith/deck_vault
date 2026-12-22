# frozen_string_literal: true

class CardSet < ApplicationRecord
  include ScryfallImport

  has_many :cards, dependent: :destroy

  # Parent/child set relationships
  belongs_to :parent_set, class_name: "CardSet", primary_key: "code", foreign_key: "parent_set_code", optional: true
  has_many :child_sets, class_name: "CardSet", primary_key: "code", foreign_key: "parent_set_code"

  # Rows and columns a binder page can have
  BINDER_GRID_SIZES = (1..6)

  # The standard order of related sets in a binder, by Scryfall's set type:
  # cards you play with first, then promos, then tokens and inserts. Scryfall
  # has no order of its own for the sets under a main set.
  STANDARD_BINDER_TYPES = %w[commander eternal masterpiece].freeze
  STANDARD_BINDER_TYPES_LAST = %w[promo token minigame memorabilia].freeze

  # A set code as Scryfall writes it: lower-case letters and digits
  CODE_FORMAT = /\A[a-z0-9]+\z/

  # A code typed in capitals or with spaces around it is the same set
  normalizes :code, :parent_set_code, with: ->(code) { code.to_s.strip.downcase.presence }

  validates :code, :name, presence: true
  validates :code, uniqueness: true, format: { with: CODE_FORMAT, allow_blank: true }
  validates :binder_rows, :binder_columns, inclusion: { in: BINDER_GRID_SIZES }, allow_nil: true
  validates :binder_position, numericality: { only_integer: true, greater_than: 0 }, allow_nil: true
  validates :binder_pages_per_binder, numericality: { only_integer: true, greater_than_or_equal_to: 0 }, allow_nil: true

  # Enable Turbo Streams broadcasting for this model
  # Note: We handle broadcasts manually in DownloadCardImagesJob to pass total_cards
  broadcasts_to ->(card_set) { "card_set_#{card_set.id}_progress" },
                target: ->(card_set) { "progress-#{card_set.id}" },
                partial: "card_sets/images_stats_card"

  # Related sets in the order they follow the main set in its binder: the
  # ones given a place first, then the rest in the order they were downloaded
  scope :in_binder_order, -> { order(Arel.sql("binder_position IS NULL"), :binder_position, :id) }

  enum :download_status, { pending: "pending", downloading: "downloading", completed: "completed", failed: "failed" }

  # Every set under this one, in the order they follow it in its binder:
  # each related set, then the sets under that one (Scryfall files a
  # commander set's tokens under the commander set, not under the main set).
  # A set is listed once, whatever the parent codes say.
  def related_sets(seen = [ code ])
    self.class.where(parent_set_code: code).where.not(code: seen).in_binder_order.flat_map do |set|
      seen << set.code
      [ set, *set.related_sets(seen) ]
    end
  end

  # The set at the top of the sets this one is filed under: the one whose
  # binder it is in. A set without a downloaded parent is its own main set.
  def main_set(seen = [])
    parent = self.class.find_by(code: parent_set_code) if parent_set_code.present? && seen.exclude?(parent_set_code)

    parent ? parent.main_set(seen << code) : self
  end

  # Marks every card of the set as placed in the binder, including the
  # related sets shown with it. Returns how many markers were cleared.
  def clear_placement_markers
    set_ids = include_subsets? ? [ id, *related_sets.map(&:id) ] : [ id ]

    CollectionCard.needs_placement
                  .where(card_id: Card.where(card_set_id: set_ids).select(:id))
                  .update_all(needs_placement_at: nil)
  end

  # Moves this related set one place :up or :down among the sets that share
  # its parent's binder. Returns false when it has no parent or is already at
  # that end.
  def move_in_binder(direction)
    return false if parent_set_code.blank?

    siblings = CardSet.where(parent_set_code: parent_set_code).in_binder_order.to_a
    from = siblings.index(self)
    to = from + (direction.to_s == "up" ? -1 : 1)
    return false unless to.between?(0, siblings.size - 1)

    siblings.insert(to, siblings.delete_at(from))
    transaction do
      # Only the position is written, so the other sets are not validated again
      siblings.each_with_index { |set, index| set.update_columns(binder_position: index + 1) }
    end
    true
  end

  # Makes the binder of a newly downloaded set ready to hold all of it: the
  # related sets are included, in the standard order
  def prepare_binder
    update(include_subsets: true)
    use_standard_binder_order
  end

  # Puts the related sets of this set in the standard order: by type, then
  # by code. The sets under a related set are ordered the same way and stay
  # right after it.
  def use_standard_binder_order(seen = [ code ])
    transaction do
      children = CardSet.where(parent_set_code: code).where.not(code: seen).to_a
      seen.concat(children.map(&:code))

      children.sort_by { |set| [ set.standard_binder_rank, set.code ] }.each_with_index do |set, index|
        set.update_columns(binder_position: index + 1)
        set.use_standard_binder_order(seen)
      end
    end
  end

  # Where this set's type comes in the standard order; a type the lists do
  # not name comes between the two
  def standard_binder_rank
    first = STANDARD_BINDER_TYPES.index(set_type)
    return first if first

    last = STANDARD_BINDER_TYPES_LAST.index(set_type)
    STANDARD_BINDER_TYPES.size + (last ? last + 1 : 0)
  end

  # Marks the set as downloading its images, unless every card has its image
  # already. The image jobs are queued first and a small set can be finished
  # before this runs, so the check and the change are one statement: a set
  # that a job just completed is not put back to downloading.
  def mark_downloading
    own_cards = Card.where("cards.card_set_id = card_sets.id")
    without_image = own_cards.where(image_path: nil).arel.exists

    self.class.where(id: id).where(without_image.or(own_cards.arel.exists.not)).update_all(download_status: :downloading)
    reload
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
