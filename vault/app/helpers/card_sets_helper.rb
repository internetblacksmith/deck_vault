# frozen_string_literal: true

module CardSetsHelper
  RARITY_CLASSES = {
    "common" => "text-umber-400",
    "uncommon" => "text-umber-200",
    "rare" => "text-accent-bright",
    "mythic" => "text-wax-300"
  }.freeze

  # The palette's wax-300, accent-bright and moss-300 as red, green and blue
  PERCENTAGE_COLORS = { 0 => [ 229, 155, 134 ], 50 => [ 227, 196, 118 ], 100 => [ 169, 203, 140 ] }.freeze

  # The text colour class for a card's rarity
  def rarity_class(rarity)
    RARITY_CLASSES.fetch(rarity.to_s.downcase, RARITY_CLASSES["common"])
  end

  # Format collector number like on physical cards: SET001, SET001a
  # Examples: "1" -> "TLA001", "297a" -> "TLA297a"
  def formatted_collector_number(collector_number, set_code)
    return "" if collector_number.blank?

    # Extract numeric part and suffix (e.g., "297a" -> "297", "a")
    match = collector_number.to_s.match(/^(\d+)(.*)$/)
    return "#{set_code.upcase}#{collector_number}" unless match

    num_part = match[1].to_i
    suffix = match[2].to_s

    # Format: SET + zero-padded number (3 digits) + suffix
    "#{set_code.upcase}#{format('%03d', num_part)}#{suffix}"
  end

  # Calculate which binder page a card would be on based on its position
  # Position is 1-indexed (first card is position 1)
  def calculate_binder_page(position, cards_per_page)
    return 1 if position <= 0 || cards_per_page <= 0

    ((position - 1) / cards_per_page) + 1
  end

  # A colour for a percentage: wax red at 0, gilt at 50, moss green at 100,
  # blended in between
  def percentage_color(percent)
    percent = percent.to_f.clamp(0, 100)
    low, high = percent < 50 ? [ 0, 50 ] : [ 50, 100 ]
    ratio = (percent - low) / 50.0
    channels = PERCENTAGE_COLORS[low].zip(PERCENTAGE_COLORS[high]).map { |from, to| (from + (to - from) * ratio).round }

    format("#%02x%02x%02x", *channels)
  end
end
