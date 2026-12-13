# frozen_string_literal: true

# Restores owned quantities from backup files made by CollectionExport.backup.
# Add each file, then read how many cards were restored, how many were
# skipped and what went wrong.
class CollectionRestore
  attr_reader :imported, :skipped, :errors

  def initialize
    @imported = 0
    @skipped = 0
    @errors = []
  end

  # name is used in error messages; json is the file's text
  def add(name, json)
    entries = entries_from(JSON.parse(json))
    return @errors << "#{name}: Invalid backup file format" unless entries

    entries.each { |entry| restore(entry) ? @imported += 1 : @skipped += 1 }
  rescue JSON::ParserError
    @errors << "#{name}: Invalid JSON file"
  end

  private

  def entries_from(data)
    data["collection"] if data.is_a?(Hash) && data["collection"].is_a?(Array)
  end

  # False when the entry is malformed, its card is not in the database or
  # its quantities are not valid
  def restore(entry)
    return false unless well_formed?(entry)

    # card_set is loaded because saving a collection card touches its card
    card = Card.includes(:card_set).find_by(id: entry["card_id"])
    return false unless card

    CollectionCard.set_copies(card, regular: entry["quantity"].to_i, foil: entry["foil_quantity"].to_i).errors.none?
  end

  # A card id and quantities of the kinds a backup holds; a missing quantity counts as 0
  def well_formed?(entry)
    entry.is_a?(Hash) && entry["card_id"].is_a?(String) &&
      entry.values_at("quantity", "foil_quantity").all? { |value| countable?(value) }
  end

  # 1e400 parses as infinity, which has no whole number
  def countable?(value)
    value.nil? || value.is_a?(Integer) || value.is_a?(String) || (value.is_a?(Float) && value.finite?)
  end
end
