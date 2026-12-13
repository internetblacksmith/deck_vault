# frozen_string_literal: true

class CollectionCard < ApplicationRecord
  belongs_to :card, touch: true

  # More copies of one card than anyone owns, and well inside the column's range
  MAX_COPIES = 100_000

  validates :card_id, presence: true, uniqueness: true
  validates :quantity, :foil_quantity,
            numericality: { only_integer: true, greater_than_or_equal_to: 0, less_than_or_equal_to: MAX_COPIES },
            allow_nil: true
  validates :page_number, numericality: { greater_than: 0, less_than_or_equal_to: 200 }, allow_nil: true

  # Scope for cards that need physical placement in binder
  scope :needs_placement, -> { where.not(needs_placement_at: nil) }

  # Adds copies of a card to what is already owned. With needs_placement, the
  # card is marked as waiting to be put in the binder. Returns the record;
  # check its errors to see whether it was saved.
  def self.add_copies(card, regular: 0, foil: 0, needs_placement: false)
    record_for(card).tap do |record|
      record.quantity = record.quantity.to_i + regular if regular.positive?
      record.foil_quantity = record.foil_quantity.to_i + foil if foil.positive?
      record.needs_placement_at = Time.current if needs_placement
      record.save
    end
  end

  # Sets how many copies of a card are owned, replacing the current number.
  # A quantity that is not given is left as it is.
  def self.set_copies(card, regular: nil, foil: nil)
    record_for(card).tap do |record|
      record.quantity = regular unless regular.nil?
      record.foil_quantity = foil unless foil.nil?
      record.save
    end
  end

  def self.record_for(card)
    find_or_initialize_by(card_id: card.id).tap { |record| record.card = card }
  end
  private_class_method :record_for

  def needs_placement?
    needs_placement_at.present?
  end

  # Touch the associated card when this record is updated
  # This automatically invalidates fragment caches that depend on card.updated_at
end
