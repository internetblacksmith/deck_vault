require 'rails_helper'

RSpec.describe CardSet::ScryfallImport do
  describe '.import_from_scryfall' do
    let(:set_details) do
      { 'code' => 'tst', 'name' => 'Test Set', 'card_count' => 1, 'released_at' => '2024-01-01', 'set_type' => 'expansion', 'parent_set_code' => nil }
    end

    let(:card_data) do
      [ { id: '11111111-1111-4111-8111-111111111111', name: 'Test Card', image_uris: '{}', rarity: 'common', collector_number: '1' } ]
    end

    before do
      stub_request(:get, 'https://api.scryfall.com/sets/tst')
        .to_return(status: 200, body: set_details.to_json, headers: { 'Content-Type' => 'application/json' })

      stub_request(:get, 'https://api.scryfall.com/cards/search')
        .with(query: { q: 'set:tst unique:prints', page: 1 })
        .to_return(status: 200, body: { data: [ { id: '11111111-1111-4111-8111-111111111111', name: 'Test Card', image_uris: {} } ], has_more: false }.to_json, headers: { 'Content-Type' => 'application/json' })

      stub_request(:get, 'https://api.scryfall.com/sets')
        .to_return(status: 200, body: { data: [] }.to_json, headers: { 'Content-Type' => 'application/json' })

      allow(DownloadCardImagesJob).to receive(:perform_later)
    end

    context 'when Scryfall does not return the set details' do
      before do
        stub_request(:get, 'https://api.scryfall.com/sets/tst').to_return(status: 503, body: '')
      end

      it 'returns nil and saves no set' do
        expect(CardSet.import_from_scryfall('tst')).to be_nil
        expect(CardSet.where(code: 'tst')).to be_empty
      end

      it 'queues no image downloads' do
        expect { CardSet.import_from_scryfall('tst') }.not_to have_enqueued_job(DownloadCardImagesJob)
      end
    end

    it 'creates card set in database' do
      expect {
        CardSet.import_from_scryfall('tst')
      }.to change(CardSet, :count).by(1)

      card_set = CardSet.find_by(code: 'tst')
      expect(card_set.name).to eq('Test Set')
    end

    it 'creates cards in database' do
      expect {
        CardSet.import_from_scryfall('tst')
      }.to change(Card, :count).by(1)
    end

    it 'queues image download jobs' do
      expect(DownloadCardImagesJob).to receive(:perform_later).with('11111111-1111-4111-8111-111111111111')
      CardSet.import_from_scryfall('tst')
    end

    it 'returns the card set' do
      result = CardSet.import_from_scryfall('tst')
      expect(result).to be_a(CardSet)
      expect(result.code).to eq('tst')
    end

    context 'with include_children: true' do
      before do
        stub_request(:get, 'https://api.scryfall.com/sets')
          .to_return(
            status: 200,
            body: { data: [ { code: 'tst', name: 'Test Set', parent_set_code: nil }, { code: 'ptst', name: 'Test Promos', parent_set_code: 'tst' } ] }.to_json,
            headers: { 'Content-Type' => 'application/json' }
          )

        stub_request(:get, 'https://api.scryfall.com/sets/ptst')
          .to_return(status: 200, body: { 'code' => 'ptst', 'name' => 'Test Promos', 'card_count' => 1, 'parent_set_code' => 'tst' }.to_json, headers: { 'Content-Type' => 'application/json' })

        stub_request(:get, 'https://api.scryfall.com/cards/search')
          .with(query: { q: 'set:ptst unique:prints', page: 1 })
          .to_return(status: 200, body: { data: [ { id: '22222222-2222-4222-8222-222222222222', name: 'Promo Card', image_uris: {} } ], has_more: false }.to_json, headers: { 'Content-Type' => 'application/json' })
      end

      it 'downloads child sets' do
        expect {
          CardSet.import_from_scryfall('tst', include_children: true)
        }.to change(CardSet, :count).by(2)
      end
    end

    context 'when set details fetch fails' do
      before do
        stub_request(:get, 'https://api.scryfall.com/sets/bad')
          .to_return(status: 404, body: { object: 'error' }.to_json)

        stub_request(:get, 'https://api.scryfall.com/cards/search')
          .with(query: { q: 'set:bad unique:prints', page: 1 })
          .to_return(status: 200, body: { data: [], has_more: false }.to_json, headers: { 'Content-Type' => 'application/json' })
      end

      it 'returns nil instead of a set that was never saved' do
        expect(CardSet.import_from_scryfall('bad', include_children: false)).to be_nil
        expect(CardSet.where(code: 'bad')).to be_empty
      end
    end

    context 'when card fetch returns empty results' do
      before do
        stub_request(:get, 'https://api.scryfall.com/sets/empty')
          .to_return(status: 200, body: { 'code' => 'empty', 'name' => 'Empty Set', 'card_count' => 0 }.to_json, headers: { 'Content-Type' => 'application/json' })

        stub_request(:get, 'https://api.scryfall.com/cards/search')
          .with(query: { q: 'set:empty unique:prints', page: 1 })
          .to_return(status: 404, body: { object: 'error', details: 'No cards found' }.to_json)

        stub_request(:get, 'https://api.scryfall.com/sets')
          .to_return(status: 200, body: { data: [] }.to_json, headers: { 'Content-Type' => 'application/json' })
      end

      it 'creates set with no cards' do
        result = CardSet.import_from_scryfall('empty', include_children: false)
        expect(result).to be_a(CardSet)
        expect(result.cards.count).to eq(0)
      end
    end

    it 'reads a code typed in capitals as the same set' do
      card_set = CardSet.import_from_scryfall('TST')

      expect(card_set.code).to eq('tst')
      expect(a_request(:get, 'https://api.scryfall.com/sets/tst')).to have_been_made.once
    end

    it 'asks Scryfall nothing for a code that is not letters and digits' do
      expect(CardSet.import_from_scryfall('tst or set:m19')).to be_nil
      expect(CardSet.import_from_scryfall([ 'tst' ])).to be_nil
      expect(CardSet.import_from_scryfall(nil)).to be_nil

      expect(a_request(:get, /api\.scryfall\.com/)).not_to have_been_made
    end

    context 'when Scryfall returns a card whose id is not a UUID' do
      before do
        stub_request(:get, 'https://api.scryfall.com/cards/search')
          .with(query: { q: 'set:tst unique:prints', page: 1 })
          .to_return(status: 200, body: { data: [ { id: '../../etc/x', name: 'Odd Card', image_uris: {} } ], has_more: false }.to_json, headers: { 'Content-Type' => 'application/json' })
      end

      it 'saves the set without that card and queues no image download' do
        card_set = CardSet.import_from_scryfall('tst')

        expect(card_set.cards.count).to eq(0)
        expect(DownloadCardImagesJob).not_to have_received(:perform_later)
      end
    end

    context 'when the set is already here' do
      let!(:card_set) { create(:card_set, code: 'tst', name: 'Test Set') }

      it 'adds the cards it lacks and does not ask for the set again' do
        expect { CardSet.import_from_scryfall('tst') }.to change(card_set.cards, :count).by(1)

        expect(CardSet.where(code: 'tst').count).to eq(1)
        expect(a_request(:get, 'https://api.scryfall.com/sets/tst')).not_to have_been_made
      end

      it 'does not save a card twice' do
        CardSet.import_from_scryfall('tst')

        expect { CardSet.import_from_scryfall('tst') }.not_to change(Card, :count)
      end
    end

    context 'with a child set' do
      before do
        stub_request(:get, 'https://api.scryfall.com/sets')
          .to_return(status: 200, body: { data: [ { code: 'ptst', name: 'Test Promos', parent_set_code: 'tst' } ] }.to_json, headers: { 'Content-Type' => 'application/json' })
        stub_request(:get, 'https://api.scryfall.com/sets/ptst')
          .to_return(status: 200, body: { 'code' => 'ptst', 'name' => 'Test Promos', 'card_count' => 0, 'parent_set_code' => 'tst' }.to_json, headers: { 'Content-Type' => 'application/json' })
        stub_request(:get, 'https://api.scryfall.com/cards/search')
          .with(query: { q: 'set:ptst unique:prints', page: 1 }).to_return(status: 404)
      end

      it 'marks the child set as downloading' do
        CardSet.import_from_scryfall('tst')

        expect(CardSet.find_by(code: 'ptst')).to be_downloading
      end

      it 'downloads a set filed under the child set too' do
        stub_request(:get, 'https://api.scryfall.com/sets')
          .to_return(status: 200, body: { data: [ { code: 'ptst', parent_set_code: 'tst' }, { code: 'tptst', parent_set_code: 'ptst' } ] }.to_json, headers: { 'Content-Type' => 'application/json' })
        stub_request(:get, 'https://api.scryfall.com/sets/tptst')
          .to_return(status: 200, body: { 'code' => 'tptst', 'name' => 'Test Promo Tokens', 'card_count' => 0, 'parent_set_code' => 'ptst' }.to_json, headers: { 'Content-Type' => 'application/json' })
        stub_request(:get, 'https://api.scryfall.com/cards/search')
          .with(query: { q: 'set:tptst unique:prints', page: 1 }).to_return(status: 404)

        CardSet.import_from_scryfall('tst')

        expect(CardSet.find_by(code: 'tptst')).to be_downloading
      end

      it 'makes the binder of a new set include its related sets' do
        expect(CardSet.import_from_scryfall('tst')).to be_include_subsets
        expect(CardSet.find_by(code: 'ptst').binder_position).to eq(1)
      end

      it 'leaves the binder of a set that is already here as it is' do
        create(:card_set, code: 'tst', include_subsets: false)

        expect(CardSet.import_from_scryfall('tst')).not_to be_include_subsets
        expect(CardSet.find_by(code: 'ptst').binder_position).to be_nil
      end

      it 'leaves the child set out when told to' do
        CardSet.import_from_scryfall('tst', include_children: false)

        expect(CardSet.find_by(code: 'ptst')).to be_nil
      end
    end

    context 'when the request for the set times out' do
      before { stub_request(:get, 'https://api.scryfall.com/sets/tst').to_timeout }

      it 'returns nil and saves no set' do
        expect(CardSet.import_from_scryfall('tst')).to be_nil
        expect(CardSet.count).to eq(0)
      end
    end

    context 'when the request for the cards fails on the network' do
      before do
        stub_request(:get, 'https://api.scryfall.com/cards/search')
          .with(query: { q: 'set:tst unique:prints', page: 1 }).to_raise(SocketError.new('Network error'))
        allow(Rails.logger).to receive(:error)
      end

      it 'saves the set without cards and logs the error' do
        card_set = CardSet.import_from_scryfall('tst')

        expect(card_set.cards.count).to eq(0)
        expect(Rails.logger).to have_received(:error).with(/Error fetching cards for set tst/)
      end
    end
  end

  describe '.import_family_from_scryfall' do
    let(:catalog) do
      [ { code: 'fam', parent_set_code: nil }, { code: 'cfam', parent_set_code: 'fam', set_type: 'commander' },
        { code: 'tcfam', parent_set_code: 'cfam', set_type: 'token' }, { code: 'tfam', parent_set_code: 'fam', set_type: 'token' } ]
    end

    before do
      stub_request(:get, 'https://api.scryfall.com/sets')
        .to_return(status: 200, body: { data: catalog }.to_json, headers: { 'Content-Type' => 'application/json' })
      catalog.each do |set|
        stub_request(:get, "https://api.scryfall.com/sets/#{set[:code]}")
          .to_return(status: 200, body: { name: "Set #{set[:code]}", card_count: 0, **set }.to_json, headers: { 'Content-Type' => 'application/json' })
      end
      stub_request(:get, 'https://api.scryfall.com/cards/search').with(query: hash_including({})).to_return(status: 404)
    end

    it 'downloads the main set and every set under it from one token set code' do
      added = CardSet.import_family_from_scryfall('TCFAM')

      expect(added.map(&:code)).to eq(%w[fam cfam tcfam tfam])
      expect(CardSet.find_by(code: 'fam')).to be_include_subsets
      expect(CardSet.find_by(code: 'fam').related_sets.map(&:code)).to eq(%w[cfam tcfam tfam])
    end

    it 'adds only the sets that are missing and leaves the binder of a set that is here' do
      create(:card_set, code: 'fam', include_subsets: false)
      create(:card_set, code: 'tfam', parent_set_code: 'fam')

      expect(CardSet.import_family_from_scryfall('tcfam').map(&:code)).to eq(%w[cfam tcfam])
      expect(CardSet.find_by(code: 'fam')).not_to be_include_subsets
      expect(a_request(:get, 'https://api.scryfall.com/sets/fam')).not_to have_been_made
    end

    it 'downloads the set alone when Scryfall does not list it' do
      stub_request(:get, 'https://api.scryfall.com/sets/solo')
        .to_return(status: 200, body: { code: 'solo', name: 'Solo', card_count: 0 }.to_json, headers: { 'Content-Type' => 'application/json' })

      expect(CardSet.import_family_from_scryfall('solo').map(&:code)).to eq(%w[solo])
    end

    it 'keeps the sets it added when one of the family cannot be read' do
      stub_request(:get, 'https://api.scryfall.com/sets/cfam').to_timeout

      expect(CardSet.import_family_from_scryfall('tfam').map(&:code)).to eq(%w[fam tcfam tfam])
    end

    it 'adds nothing for a code that is not a set code' do
      expect(CardSet.import_family_from_scryfall('../etc')).to eq([])
    end
  end

  describe '#refresh_from_scryfall' do
    let(:card_set) { create(:card_set, code: 'tst', name: 'Test Set', card_count: 1) }
    let(:json) { { 'Content-Type' => 'application/json' } }

    def stub_cards(*cards)
      stub_request(:get, 'https://api.scryfall.com/cards/search')
        .with(query: { q: 'set:tst unique:prints', page: 1 })
        .to_return(status: 200, body: { data: cards, has_more: false }.to_json, headers: json)
    end

    before do
      stub_request(:get, 'https://api.scryfall.com/sets/tst')
        .to_return(status: 200, body: { code: 'tst', name: 'Test Set Renamed', card_count: 2 }.to_json, headers: json)
      allow(DownloadCardImagesJob).to receive(:perform_later)
    end

    context 'when cards exist with missing images' do
      let!(:card_with_image) { create(:card, card_set: card_set, name: 'Card With Image', image_path: 'card_images/abc.jpg') }
      let!(:card_without_image) { create(:card, card_set: card_set, name: 'Card Without Image', image_path: nil) }

      before do
        stub_cards({ id: card_with_image.id, name: 'Card With Image' }, { id: card_without_image.id, name: 'Card Without Image' })
      end

      it 'queues an image download only for the card without an image' do
        card_set.refresh_from_scryfall

        expect(DownloadCardImagesJob).to have_received(:perform_later).with(card_without_image.id).once
        expect(DownloadCardImagesJob).not_to have_received(:perform_later).with(card_with_image.id)
      end

      it 'returns the counts' do
        expect(card_set.refresh_from_scryfall).to eq(added: 0, updated: 2, images_queued: 1)
      end

      it 'keeps the image that is already downloaded' do
        card_set.refresh_from_scryfall

        expect(card_with_image.reload.image_path).to eq('card_images/abc.jpg')
      end
    end

    context 'when Scryfall has a card that is not here yet' do
      before { stub_cards({ id: '33333333-3333-4333-8333-333333333333', name: 'New Card', collector_number: '7' }) }

      it 'adds the card and queues its image download' do
        expect(card_set.refresh_from_scryfall).to eq(added: 1, updated: 0, images_queued: 1)

        expect(card_set.cards.find('33333333-3333-4333-8333-333333333333').collector_number).to eq('7')
        expect(DownloadCardImagesJob).to have_received(:perform_later).with('33333333-3333-4333-8333-333333333333').once
      end
    end

    context 'when a card changed at Scryfall' do
      let!(:card) { create(:card, card_set: card_set, name: 'Old Name', image_path: 'card_images/abc.jpg') }

      before { stub_cards({ id: card.id, name: 'New Name', rarity: 'mythic' }) }

      it 'updates the card and leaves its copies in the collection alone' do
        collection_card = create(:collection_card, card: card, quantity: 3)

        card_set.refresh_from_scryfall

        expect(card.reload).to have_attributes(name: 'New Name', rarity: 'mythic')
        expect(collection_card.reload.quantity).to eq(3)
      end

      it 'queues no image download' do
        expect(card_set.refresh_from_scryfall[:images_queued]).to eq(0)
        expect(DownloadCardImagesJob).not_to have_received(:perform_later)
      end
    end

    context 'when a double-faced card has both images' do
      let!(:card) do
        create(:card, :double_faced, card_set: card_set, image_path: 'card_images/front.jpg', back_image_path: 'card_images/back.jpg')
      end

      before do
        stub_cards({ id: card.id, name: card.name, card_faces: [
          { image_uris: { normal: 'https://example.com/front.jpg' } },
          { image_uris: { normal: 'https://example.com/back.jpg' } }
        ] })
      end

      it 'keeps the paths of both images' do
        card_set.refresh_from_scryfall

        expect(card.reload).to have_attributes(image_path: 'card_images/front.jpg', back_image_path: 'card_images/back.jpg')
      end
    end

    it 'updates the name and the card count of the set' do
      stub_cards({ id: '33333333-3333-4333-8333-333333333333', name: 'New Card' })

      card_set.refresh_from_scryfall

      expect(card_set.reload).to have_attributes(name: 'Test Set Renamed', card_count: 2)
    end

    it 'keeps the name and the card count when Scryfall does not return the set' do
      stub_cards({ id: '33333333-3333-4333-8333-333333333333', name: 'New Card' })
      stub_request(:get, 'https://api.scryfall.com/sets/tst').to_return(status: 500)

      expect(card_set.refresh_from_scryfall).to eq(added: 1, updated: 0, images_queued: 1)
      expect(card_set.reload).to have_attributes(name: 'Test Set', card_count: 1)
    end

    context 'when Scryfall returns no cards' do
      before do
        stub_request(:get, 'https://api.scryfall.com/cards/search')
          .with(query: { q: 'set:tst unique:prints', page: 1 }).to_return(status: 500)
      end

      it 'returns an error and no counts' do
        expect(card_set.refresh_from_scryfall).to eq(added: 0, updated: 0, images_queued: 0, error: 'Failed to fetch cards from Scryfall')
      end
    end

    context 'when Scryfall cannot be reached' do
      before do
        stub_request(:get, 'https://api.scryfall.com/cards/search')
          .with(query: { q: 'set:tst unique:prints', page: 1 }).to_timeout
      end

      it 'returns an error and changes nothing' do
        result = card_set.refresh_from_scryfall

        expect(result[:error]).to be_present
        expect(card_set.reload).to have_attributes(name: 'Test Set', card_count: 1)
      end
    end
  end
end
