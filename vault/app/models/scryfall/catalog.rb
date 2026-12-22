# frozen_string_literal: true

module Scryfall
  # The sets Scryfall offers, as attributes for CardSet. A catalog asks
  # Scryfall once and keeps the answer. When Scryfall cannot be reached the
  # catalog is empty.
  class Catalog
    def initialize(client: Client.new)
      @client = client
    end

    def sets
      @sets ||= load_sets
    end

    # The sets that have no parent, each with its child sets (promos, tokens
    # and so on) under :children
    def grouped
      children = sets.select { |set| set[:parent_set_code].present? }.group_by { |set| set[:parent_set_code] }

      sets.select { |set| set[:parent_set_code].nil? }.map do |parent|
        { **parent, children: children.fetch(parent[:code], []) }
      end
    end

    # Codes of the sets whose parent is this set
    def child_codes(parent_code)
      sets.select { |set| set[:parent_set_code] == parent_code }.pluck(:code)
    end

    # Codes of every set under this set, however deep: each child, then the
    # sets under that child. A set is listed once, whatever the parent codes
    # say.
    def descendant_codes(code, seen = [ code ])
      (child_codes(code) - seen).flat_map do |child_code|
        next [] if seen.include?(child_code)

        seen << child_code
        [ child_code, *descendant_codes(child_code, seen) ]
      end
    end

    # Code of the set at the top of the sets this one is filed under. The code
    # itself when the set has no parent or Scryfall does not list it.
    def main_code(code, seen = [])
      parent_code = sets.find { |set| set[:code] == code }&.dig(:parent_set_code)
      return code if parent_code.blank? || seen.include?(parent_code)

      main_code(parent_code, seen << code)
    end

    private

    attr_reader :client

    def load_sets
      client.sets.map { |payload| attributes(payload) }
    rescue *NetworkErrors::ALL => e
      Rails.logger.error("Error fetching sets from Scryfall: #{e.message}")
      []
    end

    def attributes(payload)
      {
        code: payload["code"],
        name: payload["name"],
        released_at: payload["released_at"],
        card_count: payload["card_count"],
        scryfall_uri: payload["scryfall_uri"],
        set_type: payload["set_type"],
        parent_set_code: payload["parent_set_code"]
      }
    end
  end
end
