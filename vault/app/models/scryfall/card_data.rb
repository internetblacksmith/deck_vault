# frozen_string_literal: true

module Scryfall
  # One card as Scryfall describes it, read into what a Card row stores
  class CardData
    def initialize(payload)
      @payload = payload
    end

    # Attributes for a Card. The id is Scryfall's, which is the primary key.
    # The image paths are empty: a job downloads the images later.
    def attributes
      {
        id: payload["id"],
        name: payload["name"],
        mana_cost: payload["mana_cost"],
        type_line: payload["type_line"],
        oracle_text: payload["oracle_text"],
        rarity: payload["rarity"],
        image_uris: image_uris&.to_json,
        back_image_uris: back_image_uris&.to_json,
        collector_number: payload["collector_number"],
        image_path: nil,
        back_image_path: nil,
        foil: payload.fetch("foil", false),
        nonfoil: payload.fetch("nonfoil", true)
      }
    end

    # Image addresses of the front, by size. Nil when Scryfall has no image.
    def image_uris
      payload["image_uris"].presence || faces.dig(0, "image_uris")
    end

    # Image addresses of the back. Nil for a card with one face, and for a
    # card whose two faces share one image.
    def back_image_uris
      faces.dig(1, "image_uris") if payload["image_uris"].blank?
    end

    private

    attr_reader :payload

    def faces
      payload["card_faces"] || []
    end
  end
end
