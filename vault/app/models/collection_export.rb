# frozen_string_literal: true

# Builds the downloadable views of the collection: a backup of what is
# owned, the full data for the showcase site, and the spare copies.
class CollectionExport
  OWNED = "collection_cards.quantity > 0 OR collection_cards.foil_quantity > 0"
  SPARE = "collection_cards.quantity > 1 OR collection_cards.foil_quantity > 1"

  class << self
    # Card ids and quantities only: enough to restore the collection
    def backup
      collection = CollectionCard
        .where("quantity > 0 OR foil_quantity > 0")
        .pluck(:card_id, :quantity, :foil_quantity)
        .map { |card_id, quantity, foil_quantity| { card_id: card_id, quantity: quantity || 0, foil_quantity: foil_quantity || 0 } }

      { version: 1, exported_at: Time.current.iso8601, total_cards: collection.size, collection: collection }
    end

    # Every owned card with its details and image addresses, plus the sets
    def showcase
      sets = CardSet.includes(cards: :collection_card).order(:name).map { |card_set| set_data(card_set) }
      cards = cards_matching(OWNED).map { |card| card_data(card) }

      {
        version: 2,
        export_type: "showcase",
        exported_at: Time.current.iso8601,
        stats: {
          total_unique: cards.count,
          total_cards: cards.sum { |card| card[:quantity] + card[:foil_quantity] },
          total_foils: cards.sum { |card| card[:foil_quantity] },
          sets_collected: sets.count { |set| set[:owned_count].positive? }
        },
        sets: sets.select { |set| set[:owned_count].positive? },
        cards: cards
      }
    end

    # Cards owned more than once, with how many copies are spare
    def duplicates
      cards = cards_matching(SPARE)
        .map { |card| duplicate_data(card) }
        .select { |card| card[:duplicate_quantity].positive? || card[:duplicate_foil_quantity].positive? }

      {
        version: 1,
        export_type: "duplicates",
        exported_at: Time.current.iso8601,
        stats: {
          unique_cards_with_duplicates: cards.count,
          total_duplicate_cards: cards.sum { |card| card[:duplicate_quantity] + card[:duplicate_foil_quantity] },
          total_duplicate_foils: cards.sum { |card| card[:duplicate_foil_quantity] }
        },
        cards: cards
      }
    end

    private

    def cards_matching(condition)
      Card.includes(:card_set, :collection_card).joins(:collection_card).where(condition)
    end

    def set_data(card_set)
      stats = CollectionStats.new(card_set.cards)

      {
        code: card_set.code,
        name: card_set.name,
        released_at: card_set.released_at,
        card_count: stats.total,
        owned_count: stats.owned,
        completion_percentage: stats.completion
      }
    end

    def card_data(card)
      image_uris = JSON.parse(card.image_uris || "{}")
      back_image_uris = card.back_image_uris.present? ? JSON.parse(card.back_image_uris) : nil

      {
        id: card.id,
        name: card.name,
        set_code: card.card_set.code,
        set_name: card.card_set.name,
        collector_number: card.collector_number,
        rarity: card.rarity,
        type_line: card.type_line,
        mana_cost: card.mana_cost,
        image_url: image_uris["normal"] || image_uris["large"],
        image_url_small: image_uris["small"],
        back_image_url: back_image_uris&.dig("normal") || back_image_uris&.dig("large"),
        is_foil_available: card.foil,
        is_nonfoil_available: card.nonfoil,
        quantity: card.collection_card&.quantity.to_i,
        foil_quantity: card.collection_card&.foil_quantity.to_i
      }
    end

    def duplicate_data(card)
      data = card_data(card)

      data.merge(
        duplicate_quantity: [ data[:quantity] - 1, 0 ].max,
        duplicate_foil_quantity: [ data[:foil_quantity] - 1, 0 ].max
      )
    end
  end
end
