# frozen_string_literal: true

# A card's pictures: where Scryfall keeps them and the copies on disk
module Card::Images
  extend ActiveSupport::Concern

  # Downloads the front image and stores its path. False when there is no
  # address for it or the download fails.
  def download_image
    store_image(:image_path, :front)
  end

  # The same for the back of a double-faced card
  def download_back_image
    double_faced? && store_image(:back_image_path, :back)
  end

  # Asks Scryfall for the card's current image addresses and stores them,
  # front and back. An address the card already has is kept when Scryfall
  # does not return one. False when the request fails.
  def refresh_image_uris(client: Scryfall::Client.new)
    payload = client.card(id)
    return false unless payload

    card_data = Scryfall::CardData.new(payload)
    update(
      image_uris: card_data.image_uris.presence&.to_json || image_uris,
      back_image_uris: card_data.back_image_uris.presence&.to_json || back_image_uris
    )
  rescue *NetworkErrors::ALL => e
    Rails.logger.warn("Could not refresh image addresses for card #{id}: #{e.message}")
    false
  end

  private

  def store_image(attribute, face)
    path = Card::ImageFile.download(self, face)
    path.present? && update(attribute => path)
  end
end
