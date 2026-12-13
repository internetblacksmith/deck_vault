# frozen_string_literal: true

class Card < ApplicationRecord
  include Sortable

  # Use scryfall_id (UUID) as primary key for easier backup/restore of collections
  self.primary_key = "id"

  belongs_to :card_set, touch: true
  has_one :collection_card, dependent: :destroy

  validates :name, presence: true
  validates :id, presence: true, uniqueness: true

  # Delete image file when card is destroyed
  after_destroy :delete_image_file

  # Alias for clarity - id IS the scryfall_id
  def scryfall_id
    id
  end

  # Ownership, read from the collection card (none means not owned)
  def owned?
    owned_regular? || owned_foil?
  end

  def owned_regular?
    collection_card&.quantity.to_i.positive?
  end

  def owned_foil?
    collection_card&.foil_quantity.to_i.positive?
  end

  # Check if this card has a back face (double-faced card)
  def double_faced?
    back_image_uris.present?
  end

  # Scryfall's image addresses by size ("small", "normal", "large"...), stored
  # as JSON. Empty when there are none or the stored value cannot be read.
  def front_image_uris = parse_image_uris(image_uris)
  def back_face_image_uris = parse_image_uris(back_image_uris)

  def to_image_hash
    {
      id: id,
      name: name,
      image_uris: front_image_uris
    }
  end

  def to_back_image_hash
    return nil unless double_faced?

    {
      id: id,
      name: name,
      image_uris: back_face_image_uris
    }
  end

  private

  def parse_image_uris(json)
    parsed = JSON.parse(json.presence || "{}")
    parsed.is_a?(Hash) ? parsed : {}
  rescue JSON::ParserError
    {}
  end

  def delete_image_file
    return if image_path.blank?

    file_path = Rails.root.join("storage", image_path)
    FileUtils.rm_f(file_path) if File.exist?(file_path)
  rescue SystemCallError => e
    Rails.logger.error("Error deleting image file #{image_path}: #{e.message}")
  end
end
