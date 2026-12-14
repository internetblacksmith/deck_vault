# frozen_string_literal: true

class ScryfallService
  # What a request to Scryfall, or an answer that cannot be read, can raise.
  # Anything else is a bug in this app and is not hidden.
  REQUEST_ERRORS = NetworkErrors::ALL

  def self.client
    Scryfall::Client.new
  end

  # Fetch all cards for a specific set
  def self.fetch_cards_for_set(set_code)
    client.cards_in_set(set_code).map { |payload| Scryfall::CardData.new(payload).attributes }
  rescue *REQUEST_ERRORS => e
    Rails.logger.error("Error fetching cards for set #{set_code}: #{e.message}")
    []
  end

  # Download and save a set to the database (without images)
  # If include_children is true, also downloads all child sets (promos, tokens, etc.)
  def self.download_set(set_code, include_children: true)
    card_set = download_single_set(set_code)
    return nil unless card_set

    # Download child sets if this is a parent set
    if include_children
      Scryfall::Catalog.new.child_codes(set_code).each do |child_code|
        child_set = download_single_set(child_code)
        child_set&.update(download_status: :downloading)
      end
    end

    card_set
  rescue *REQUEST_ERRORS => e
    Rails.logger.error("Error downloading set #{set_code}: #{e.message}")
    nil
  end

  # Download a single set without children
  def self.download_single_set(set_code)
    card_set = CardSet.find_by(code: set_code) || create_set(set_code)
    return nil unless card_set

    # Fetch and save cards for this set
    cards_data = fetch_cards_for_set(set_code)
    cards_data.each do |card_data|
      card = Card.find_or_create_by(id: card_data[:id]) do |c|
        c.card_set = card_set
        c.assign_attributes(card_data.except(:id))
      end

      # Queue image download as background job
      DownloadCardImagesJob.perform_later(card.id) if card.persisted? && card.image_path.blank?
    end

    card_set
  rescue *REQUEST_ERRORS => e
    Rails.logger.error("Error downloading single set #{set_code}: #{e.message}")
    nil
  end

  # Saves the set Scryfall describes under this code. Nil when Scryfall does
  # not return it or it cannot be saved.
  def self.create_set(set_code)
    set_data = fetch_set_details(set_code)
    return nil if set_data.blank?

    card_set = CardSet.new(
      code: set_code,
      **set_data.slice("name", "released_at", "card_count", "scryfall_uri", "set_type", "parent_set_code")
    )
    card_set if card_set.save
  end

  # Fetch details for a specific set
  def self.fetch_set_details(set_code)
    client.set(set_code) || {}
  rescue *REQUEST_ERRORS => e
    Rails.logger.error("Error fetching set details for #{set_code}: #{e.message}")
    {}
  end

  # Refresh cards for an existing set - adds new cards without losing collection data
  # Returns hash with :added and :updated counts
  def self.refresh_set(card_set)
    cards_data = fetch_cards_for_set(card_set.code)
    return { added: 0, updated: 0, images_queued: 0, error: "Failed to fetch cards from Scryfall" } if cards_data.empty?

    added = 0
    updated = 0
    images_queued = 0

    cards_data.each do |card_data|
      existing_card = card_set.cards.find_by(id: card_data[:id])

      if existing_card
        # Update existing card (but preserve image_path if already downloaded)
        update_attrs = card_data.except(:id, :image_path)
        update_attrs[:image_uris] = card_data[:image_uris] if card_data[:image_uris].present?
        existing_card.update(update_attrs)
        updated += 1
        # Queue image download for existing card if missing
        if existing_card.image_path.blank?
          DownloadCardImagesJob.perform_later(existing_card.id)
          images_queued += 1
        end
      else
        # Create new card
        card = card_set.cards.create(card_data)
        if card.persisted?
          added += 1
          # Queue image download for new card
          if card.image_path.blank?
            DownloadCardImagesJob.perform_later(card.id)
            images_queued += 1
          end
        end
      end
    end

    # Update set metadata
    set_details = fetch_set_details(card_set.code)
    if set_details.present?
      card_set.update(
        card_count: set_details["card_count"],
        name: set_details["name"]
      )
    end

    { added: added, updated: updated, images_queued: images_queued }
  rescue *REQUEST_ERRORS => e
    Rails.logger.error("Error refreshing set #{card_set.code}: #{e.message}")
    { added: 0, updated: 0, error: e.message }
  end
end
