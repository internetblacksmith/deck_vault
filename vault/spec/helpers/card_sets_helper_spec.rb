require 'rails_helper'

RSpec.describe CardSetsHelper, type: :helper do
  describe '#rarity_class' do
    it 'gives each rarity its text colour' do
      expect(%w[common uncommon rare mythic].map { |rarity| helper.rarity_class(rarity) })
        .to eq(%w[text-umber-400 text-umber-200 text-accent-bright text-wax-300])
    end

    it 'treats an unknown or missing rarity as common' do
      expect([ helper.rarity_class('special'), helper.rarity_class(nil) ]).to all(eq('text-umber-400'))
    end
  end

  describe '#percentage_color' do
    it 'returns the wax red for 0%' do
      color = helper.percentage_color(0)
      expect(color).to eq("#e59b86")
    end

    it 'returns the gilt for 50%' do
      color = helper.percentage_color(50)
      expect(color).to eq("#e3c476")
    end

    it 'returns the moss green for 100%' do
      color = helper.percentage_color(100)
      expect(color).to eq("#a9cb8c")
    end

    it 'interpolates colors between 0% and 50%' do
      expect(helper.percentage_color(25)).to eq("#e4b07e")
    end

    it 'interpolates colors between 50% and 100%' do
      expect(helper.percentage_color(75)).to eq("#c6c881")
    end

    it 'clamps values below 0 to 0' do
      expect(helper.percentage_color(-10)).to eq(helper.percentage_color(0))
    end

    it 'clamps values above 100 to 100' do
      expect(helper.percentage_color(150)).to eq(helper.percentage_color(100))
    end
  end
end
