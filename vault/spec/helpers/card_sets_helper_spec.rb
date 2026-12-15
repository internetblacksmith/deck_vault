require 'rails_helper'

RSpec.describe CardSetsHelper, type: :helper do
  describe '#library_summary' do
    it 'says so when there are no sets' do
      expect(helper.library_summary([])).to eq('Nothing on the shelf yet.')
    end

    it 'counts the sets and the cards owned across them' do
      first = create(:card_set)
      second = create(:card_set)
      owned = create(:card, card_set: first)
      create(:card, card_set: first)
      create(:card, card_set: second)
      create(:collection_card, card: owned, quantity: 1)

      expect(helper.library_summary([ first, second ])).to eq('2 sets on the shelf, 1 of 3 cards owned.')
    end
  end

  describe '#owned_percent' do
    it 'is a whole percentage, rounded down so that 100 means nothing is missing' do
      expect([ helper.owned_percent(0, 0), helper.owned_percent(1, 3), helper.owned_percent(299, 300), helper.owned_percent(9, 9) ])
        .to eq([ 0, 33, 99, 100 ])
    end
  end

  describe '#spine_class' do
    it 'gives a set the same one of the spine colours every time' do
      set = build(:card_set, code: 'fdn')

      expect(helper.spine_class(set)).to eq(helper.spine_class(build(:card_set, code: 'fdn')))
      expect(helper.spine_class(set)).to match(/\Avolume-spine--[0-3]\z/)
    end
  end

  describe '#volume_note' do
    it 'gives the month of release' do
      set = build(:card_set, released_at: Date.new(2024, 11, 15))

      expect(helper.volume_note(set, 42)).to eq('Released November 2024')
    end

    it 'adds that a set is complete' do
      set = build(:card_set, released_at: Date.new(2024, 8, 2))

      expect(helper.volume_note(set, 100)).to eq('Released August 2024, complete')
    end

    it 'says only that a set without a release date is complete' do
      expect(helper.volume_note(build(:card_set, released_at: nil), 100)).to eq('Complete')
    end

    it 'reports the image download while it runs' do
      set = build(:card_set, download_status: 'downloading', card_count: 200, images_downloaded: 68)

      expect(helper.volume_note(set, 0)).to eq('Downloading images, 34%')
    end
  end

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
