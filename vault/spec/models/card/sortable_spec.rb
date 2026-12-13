require 'rails_helper'

RSpec.describe Card::Sortable do
  describe '#sortable_collector_number' do
    it 'pads simple numbers with zeros' do
      expect(Card.new(collector_number: "1").sortable_collector_number).to eq("000001")
      expect(Card.new(collector_number: "42").sortable_collector_number).to eq("000042")
      expect(Card.new(collector_number: "286").sortable_collector_number).to eq("000286")
    end

    it 'handles numbers with letter suffixes' do
      expect(Card.new(collector_number: "297a").sortable_collector_number).to eq("000297a")
      expect(Card.new(collector_number: "297b").sortable_collector_number).to eq("000297b")
    end

    it 'handles numbers with special character suffixes' do
      expect(Card.new(collector_number: "363★").sortable_collector_number).to eq("000363★")
    end

    it 'sorts correctly when compared' do
      numbers = [ "10", "1", "2", "297a", "297b", "100" ]
      sorted = numbers.map { |n| Card.new(collector_number: n).sortable_collector_number }.sort
      expect(sorted).to eq([
        "000001",
        "000002",
        "000010",
        "000100",
        "000297a",
        "000297b"
      ])
    end

    it 'returns 999999 for blank values' do
      expect(Card.new(collector_number: nil).sortable_collector_number).to eq("999999")
      expect(Card.new(collector_number: "").sortable_collector_number).to eq("999999")
    end
  end

  describe '#color_sort_value' do
    it 'returns correct value for mono-colored cards' do
      expect(Card.new(mana_cost: "{W}").color_sort_value).to eq("1-White")
      expect(Card.new(mana_cost: "{U}").color_sort_value).to eq("2-Blue")
      expect(Card.new(mana_cost: "{B}").color_sort_value).to eq("3-Black")
      expect(Card.new(mana_cost: "{R}").color_sort_value).to eq("4-Red")
      expect(Card.new(mana_cost: "{G}").color_sort_value).to eq("5-Green")
    end

    it 'returns colorless for cards without WUBRG' do
      expect(Card.new(mana_cost: "{3}").color_sort_value).to eq("6-Colorless")
      expect(Card.new(mana_cost: "{C}").color_sort_value).to eq("6-Colorless")
      expect(Card.new(mana_cost: nil).color_sort_value).to eq("6-Colorless")
    end

    it 'returns multi for multicolored cards' do
      expect(Card.new(mana_cost: "{W}{U}").color_sort_value).to eq("7-Multi")
      expect(Card.new(mana_cost: "{B}{R}{G}").color_sort_value).to eq("7-Multi")
    end

    it 'handles complex mana costs' do
      expect(Card.new(mana_cost: "{2}{W}{W}").color_sort_value).to eq("1-White")
      expect(Card.new(mana_cost: "{1}{U}{B}").color_sort_value).to eq("7-Multi")
    end
  end

  describe '#mana_value' do
    it 'calculates mana value for simple costs' do
      expect(Card.new(mana_cost: "{W}").mana_value).to eq(1)
      expect(Card.new(mana_cost: "{3}").mana_value).to eq(3)
      expect(Card.new(mana_cost: "{2}{W}{W}").mana_value).to eq(4)
    end

    it 'treats X as 0' do
      expect(Card.new(mana_cost: "{X}{R}").mana_value).to eq(1)
      expect(Card.new(mana_cost: "{X}{X}{G}").mana_value).to eq(1)
    end

    it 'handles nil mana cost' do
      expect(Card.new(mana_cost: nil).mana_value).to eq(0)
    end

    it 'handles hybrid mana' do
      expect(Card.new(mana_cost: "{W/U}").mana_value).to eq(1)
      expect(Card.new(mana_cost: "{2}{W/B}").mana_value).to eq(3)
    end
  end

  describe '#rarity_sort_value' do
    it 'returns correct values for each rarity' do
      expect(Card.new(rarity: "common").rarity_sort_value).to eq(1)
      expect(Card.new(rarity: "uncommon").rarity_sort_value).to eq(2)
      expect(Card.new(rarity: "rare").rarity_sort_value).to eq(3)
      expect(Card.new(rarity: "mythic").rarity_sort_value).to eq(4)
    end

    it 'returns 0 for unknown rarity' do
      expect(Card.new(rarity: nil).rarity_sort_value).to eq(0)
      expect(Card.new(rarity: "special").rarity_sort_value).to eq(0)
    end
  end

  describe "#sort_value" do
    let(:card) { Card.new(name: "Zap", collector_number: "7", rarity: "rare", mana_cost: "{2}{R}", type_line: "Instant") }

    it "gives the value for each sort field" do
      values = Card::Sortable::SORT_FIELDS.index_with { |field| card.sort_value(field) }

      expect(values).to eq("number" => "000007", "name" => "zap", "rarity" => 3, "color" => "4-Red", "mana" => 3, "type" => "instant")
    end

    it "sorts by number for an unknown field" do
      expect(card.sort_value("nonsense")).to eq("000007")
    end

    it "sorts a card without a type line first" do
      expect(Card.new(name: "x").sort_value("type")).to eq("")
    end
  end
end
