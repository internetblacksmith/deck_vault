# frozen_string_literal: true

# Values a card is ordered by in the table, grid and binder views
module Card::Sortable
  RARITY_ORDER = { "common" => 1, "uncommon" => 2, "rare" => 3, "mythic" => 4 }.freeze
  COLOR_ORDER = { "W" => "1-White", "U" => "2-Blue", "B" => "3-Black", "R" => "4-Red", "G" => "5-Green" }.freeze
  SORT_FIELDS = %w[number name rarity color mana type].freeze

  # The value for one of SORT_FIELDS; an unknown field sorts by number
  def sort_value(field)
    case field
    when "name" then name.downcase
    when "rarity" then rarity_sort_value
    when "color" then color_sort_value
    when "mana" then mana_value
    when "type" then type_line&.downcase || ""
    else sortable_collector_number
    end
  end

  # Collector numbers such as "1", "297a" or "363★" as strings that sort in
  # card order: the number padded to six digits, then the suffix
  def sortable_collector_number
    return "999999" if collector_number.blank?

    match = collector_number.to_s.match(/^(\d*)(.*)$/)
    number = match[1].presence || "999999"

    format("%06d%s", number.to_i, match[2].to_s.downcase)
  end

  # Single colours in WUBRG order, then colourless, then multicolour
  def color_sort_value
    colors = COLOR_ORDER.keys.select { |color| mana_cost.to_s.include?("{#{color}}") }

    case colors.length
    when 0 then "6-Colorless"
    when 1 then COLOR_ORDER.fetch(colors.first)
    else "7-Multi"
    end
  end

  # Total mana cost: numbers count as themselves, X as 0, other symbols as 1
  def mana_value
    mana_cost.to_s.scan(/\{([^}]+)\}/).flatten.sum do |symbol|
      if symbol.match?(/^\d+$/)
        symbol.to_i
      elsif symbol == "X"
        0
      else
        1
      end
    end
  end

  def rarity_sort_value
    RARITY_ORDER.fetch(rarity, 0)
  end
end
