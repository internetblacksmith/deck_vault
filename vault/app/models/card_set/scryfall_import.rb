# frozen_string_literal: true

# Brings a set and its cards in from Scryfall, and brings them up to date
module CardSet::ScryfallImport
  extend ActiveSupport::Concern

  SCRYFALL_SET_ATTRIBUTES = %w[name released_at card_count scryfall_uri set_type parent_set_code].freeze

  class_methods do
    # Saves the set Scryfall has under this code, with its cards, and queues
    # their image downloads. A set that is already here gets the cards it
    # lacks. With include_children every set under it comes too (promos,
    # tokens and so on, and the sets filed under those), and a set that is new
    # gets its binder made ready for them. Returns the set, or nil when the code is not a set code,
    # Scryfall does not have the set or it cannot be saved.
    def import_from_scryfall(code, include_children: true, client: Scryfall::Client.new)
      code = normalize_value_for(:code, code)
      return unless CardSet::CODE_FORMAT.match?(code.to_s)

      new_set = !exists?(code: code)
      card_set = import_one_from_scryfall(code, client)
      return unless card_set

      if include_children
        related = Scryfall::Catalog.new(client: client).descendant_codes(code).filter_map do |child_code|
          import_one_from_scryfall(child_code, client)&.mark_downloading
        end
        card_set.prepare_binder if new_set && related.any?
      end

      card_set
    rescue *NetworkErrors::ALL => e
      Rails.logger.error("Error downloading set #{code}: #{e.message}")
      nil
    end

    # Brings in the whole family of the set with this code: the main set it is
    # filed under and every set under that one, so one card of a token set is
    # enough to have the binder it belongs to. Sets that are already here are
    # left as they are. Returns the sets that were added, which is none when
    # the code is not a set code or Scryfall cannot be read. A caller that
    # brings in several families passes one catalog, so Scryfall's list of
    # sets is asked for once.
    def import_family_from_scryfall(code, client: Scryfall::Client.new, catalog: Scryfall::Catalog.new(client: client))
      code = normalize_value_for(:code, code)
      return [] unless CardSet::CODE_FORMAT.match?(code.to_s)

      main_code = catalog.main_code(code)
      codes = [ main_code, *catalog.descendant_codes(main_code), code ].uniq.grep(CardSet::CODE_FORMAT)

      added = (codes - where(code: codes).pluck(:code)).filter_map do |missing_code|
        import_missing_from_scryfall(missing_code, client)
      end
      added.find { |set| set.code == main_code }&.prepare_binder if added.many?
      added
    end

    # The set as Scryfall describes it. Nil when Scryfall does not have it or
    # cannot be reached.
    def scryfall_details(code, client)
      client.set(code)
    rescue *NetworkErrors::ALL => e
      Rails.logger.error("Error fetching set details for #{code}: #{e.message}")
      nil
    end

    private

    # One set of a family. A network error loses this set only: the sets
    # added before it are kept and reported.
    def import_missing_from_scryfall(code, client)
      import_one_from_scryfall(code, client)&.mark_downloading
    rescue *NetworkErrors::ALL => e
      Rails.logger.error("Error downloading set #{code}: #{e.message}")
      nil
    end

    def import_one_from_scryfall(code, client)
      card_set = find_by(code: code) || create_from_scryfall(code, client)
      card_set&.tap { |set| set.import_cards_from_scryfall(client) }
    end

    def create_from_scryfall(code, client)
      details = scryfall_details(code, client)
      return if details.blank?

      card_set = new(code: code, **details.slice(*SCRYFALL_SET_ATTRIBUTES))
      card_set if card_set.save
    end
  end

  # Fetches the set's cards again: adds the new ones, updates the others, and
  # queues an image download for each card without an image. Copies in the
  # collection are not touched. Returns the counts under :added, :updated and
  # :images_queued, with :error when Scryfall could not be read.
  def refresh_from_scryfall(client: Scryfall::Client.new)
    cards_attributes = scryfall_cards(client)
    if cards_attributes.empty?
      return { added: 0, updated: 0, images_queued: 0, error: "Failed to fetch cards from Scryfall" }
    end

    counts = { added: 0, updated: 0, images_queued: 0 }
    cards_attributes.each do |attributes|
      card = cards.find_by(id: attributes[:id])

      if card
        card.update(attributes.except(:id))
        counts[:updated] += 1
      else
        card = cards.create(attributes)
        next unless card.persisted?

        counts[:added] += 1
      end

      next if card.image_path.present?

      DownloadCardImagesJob.perform_later(card.id)
      counts[:images_queued] += 1
    end

    details = self.class.scryfall_details(code, client)
    update(card_count: details["card_count"], name: details["name"]) if details.present?

    counts
  rescue *NetworkErrors::ALL => e
    Rails.logger.error("Error refreshing set #{code}: #{e.message}")
    { added: 0, updated: 0, error: e.message }
  end

  # Saves the cards Scryfall lists for this set that are not here yet, and
  # queues an image download for each card without an image
  def import_cards_from_scryfall(client)
    scryfall_cards(client).each do |attributes|
      card = Card.find_or_create_by(id: attributes[:id]) do |new_card|
        new_card.card_set = self
        new_card.assign_attributes(attributes.except(:id))
      end

      DownloadCardImagesJob.perform_later(card.id) if card.persisted? && card.image_path.blank?
    end
  end

  private

  def scryfall_cards(client)
    client.cards_in_set(code).map { |payload| Scryfall::CardData.new(payload).attributes }
  rescue *NetworkErrors::ALL => e
    Rails.logger.error("Error fetching cards for set #{code}: #{e.message}")
    []
  end
end
