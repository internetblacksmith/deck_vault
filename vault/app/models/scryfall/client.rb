# frozen_string_literal: true

module Scryfall
  # Asks the Scryfall API and returns what it answers, as Scryfall wrote it.
  # A request Scryfall refuses (an unknown set, for example) answers nil or an
  # empty list. A network failure or an unreadable answer raises one of
  # NetworkErrors::ALL, for the caller to handle.
  class Client
    include HTTParty

    base_uri "https://api.scryfall.com"

    # Required by the Scryfall API terms: https://scryfall.com/docs/api
    headers "User-Agent" => "DeckVault/1.0 (https://github.com/internetblacksmith/deck_vault)",
            "Accept" => "application/json"

    # Seconds to wait for a single card, which is looked up during a web request
    CARD_LOOKUP_TIMEOUT = 10

    # Seconds between the pages of one list. Scryfall asks for 50 to 100 ms.
    PAGE_DELAY = 0.1

    # Every set Scryfall knows
    def sets
      get("/sets")&.fetch("data", nil) || []
    end

    # One set by its code, or nil
    def set(code)
      get("/sets/#{escape(code)}")
    end

    # One card by its Scryfall id, or nil
    def card(id)
      get("/cards/#{escape(id)}", timeout: CARD_LOOKUP_TIMEOUT)
    end

    # Every printing in a set, variants included (full art, showcase and so
    # on). Stops at the first page Scryfall refuses and returns the cards read
    # so far.
    def cards_in_set(code)
      cards = []
      page = 1

      loop do
        sleep(PAGE_DELAY) if page > 1
        body = get("/cards/search", query: { q: "set:#{code} unique:prints", page: page })
        break unless body

        cards.concat(body["data"] || [])
        Rails.logger.info("Fetched page #{page} for set #{code} (#{cards.size} cards so far)") if page > 1
        break unless body["has_more"]

        page += 1
      end

      cards
    end

    private

    def get(path, **options)
      response = self.class.get(path, **options)
      response.parsed_response if response.success?
    end

    def escape(segment)
      ERB::Util.url_encode(segment.to_s)
    end
  end
end
