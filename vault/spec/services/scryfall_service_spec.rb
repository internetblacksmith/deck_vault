require 'rails_helper'

RSpec.describe ScryfallService do
  describe '.fetch_cards_for_set' do
    context 'when fetching single page of cards' do
      before do
        stub_request(:get, 'https://api.scryfall.com/cards/search')
          .with(query: { q: 'set:tst unique:prints', page: 1 })
          .to_return(
            status: 200,
            body: {
              data: [
                { id: 'card-1', name: 'Card One', rarity: 'common', collector_number: '1', image_uris: { normal: 'https://example.com/1.jpg' } },
                { id: 'card-2', name: 'Card Two', rarity: 'rare', collector_number: '2', image_uris: { normal: 'https://example.com/2.jpg' } }
              ],
              has_more: false
            }.to_json,
            headers: { 'Content-Type' => 'application/json' }
          )
      end

      it 'returns array of formatted cards' do
        result = described_class.fetch_cards_for_set('tst')
        expect(result.length).to eq(2)
        expect(result.first[:id]).to eq('card-1')
        expect(result.first[:name]).to eq('Card One')
      end
    end

    context 'when fetching paginated results' do
      before do
        stub_request(:get, 'https://api.scryfall.com/cards/search')
          .with(query: { q: 'set:tst unique:prints', page: 1 })
          .to_return(
            status: 200,
            body: { data: [ { id: 'card-1', name: 'Card One', image_uris: {} } ], has_more: true }.to_json,
            headers: { 'Content-Type' => 'application/json' }
          )

        stub_request(:get, 'https://api.scryfall.com/cards/search')
          .with(query: { q: 'set:tst unique:prints', page: 2 })
          .to_return(
            status: 200,
            body: { data: [ { id: 'card-2', name: 'Card Two', image_uris: {} } ], has_more: false }.to_json,
            headers: { 'Content-Type' => 'application/json' }
          )

        # The pause between pages is covered in the client's spec
        client = Scryfall::Client.new
        allow(client).to receive(:sleep)
        allow(described_class).to receive(:client).and_return(client)
      end

      it 'fetches all pages' do
        result = described_class.fetch_cards_for_set('tst')
        expect(result.length).to eq(2)
      end
    end

    context 'when API returns error' do
      before do
        stub_request(:get, 'https://api.scryfall.com/cards/search')
          .with(query: hash_including({}))
          .to_return(status: 404, body: { object: 'error', details: 'No cards found' }.to_json)
      end

      it 'returns empty array' do
        result = described_class.fetch_cards_for_set('invalid')
        expect(result).to eq([])
      end
    end

    context 'when network error occurs' do
      before do
        stub_request(:get, 'https://api.scryfall.com/cards/search')
          .with(query: hash_including({}))
          .to_raise(SocketError.new('Timeout'))
      end

      it 'returns empty array' do
        result = described_class.fetch_cards_for_set('tst')
        expect(result).to eq([])
      end

      it 'logs the error' do
        expect(Rails.logger).to receive(:error).with(/Error fetching cards/)
        described_class.fetch_cards_for_set('tst')
      end
    end
  end

  describe '.fetch_set_details' do
    context 'when API call succeeds' do
      before do
        stub_request(:get, 'https://api.scryfall.com/sets/lea')
          .to_return(
            status: 200,
            body: { code: 'lea', name: 'Limited Edition Alpha', card_count: 295 }.to_json,
            headers: { 'Content-Type' => 'application/json' }
          )
      end

      it 'returns set details' do
        result = described_class.fetch_set_details('lea')
        expect(result['name']).to eq('Limited Edition Alpha')
        expect(result['card_count']).to eq(295)
      end
    end

    context 'when API returns error' do
      before do
        stub_request(:get, 'https://api.scryfall.com/sets/invalid')
          .to_return(status: 404, body: { object: 'error' }.to_json)
      end

      it 'returns empty hash' do
        result = described_class.fetch_set_details('invalid')
        expect(result).to eq({})
      end
    end

    context 'when network error occurs' do
      before do
        stub_request(:get, 'https://api.scryfall.com/sets/lea')
          .to_raise(SocketError.new('Network error'))
      end

      it 'returns empty hash' do
        result = described_class.fetch_set_details('lea')
        expect(result).to eq({})
      end
    end
  end

  describe '.download_set' do
    let(:set_details) do
      { 'code' => 'tst', 'name' => 'Test Set', 'card_count' => 1, 'released_at' => '2024-01-01', 'set_type' => 'expansion', 'parent_set_code' => nil }
    end

    let(:card_data) do
      [ { id: 'card-1', name: 'Test Card', image_uris: '{}', rarity: 'common', collector_number: '1' } ]
    end

    before do
      stub_request(:get, 'https://api.scryfall.com/sets/tst')
        .to_return(status: 200, body: set_details.to_json, headers: { 'Content-Type' => 'application/json' })

      stub_request(:get, 'https://api.scryfall.com/cards/search')
        .with(query: { q: 'set:tst unique:prints', page: 1 })
        .to_return(status: 200, body: { data: [ { id: 'card-1', name: 'Test Card', image_uris: {} } ], has_more: false }.to_json, headers: { 'Content-Type' => 'application/json' })

      stub_request(:get, 'https://api.scryfall.com/sets')
        .to_return(status: 200, body: { data: [] }.to_json, headers: { 'Content-Type' => 'application/json' })

      allow(DownloadCardImagesJob).to receive(:perform_later)
    end

    context 'when Scryfall does not return the set details' do
      before do
        stub_request(:get, 'https://api.scryfall.com/sets/tst').to_return(status: 503, body: '')
      end

      it 'returns nil and saves no set' do
        expect(described_class.download_set('tst')).to be_nil
        expect(CardSet.where(code: 'tst')).to be_empty
      end

      it 'queues no image downloads' do
        expect { described_class.download_set('tst') }.not_to have_enqueued_job(DownloadCardImagesJob)
      end
    end

    it 'creates card set in database' do
      expect {
        described_class.download_set('tst')
      }.to change(CardSet, :count).by(1)

      card_set = CardSet.find_by(code: 'tst')
      expect(card_set.name).to eq('Test Set')
    end

    it 'creates cards in database' do
      expect {
        described_class.download_set('tst')
      }.to change(Card, :count).by(1)
    end

    it 'queues image download jobs' do
      expect(DownloadCardImagesJob).to receive(:perform_later).with('card-1')
      described_class.download_set('tst')
    end

    it 'returns the card set' do
      result = described_class.download_set('tst')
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
          .to_return(status: 200, body: { data: [ { id: 'promo-1', name: 'Promo Card', image_uris: {} } ], has_more: false }.to_json, headers: { 'Content-Type' => 'application/json' })
      end

      it 'downloads child sets' do
        expect {
          described_class.download_set('tst', include_children: true)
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
        expect(described_class.download_single_set('bad')).to be_nil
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
        result = described_class.download_single_set('empty')
        expect(result).to be_a(CardSet)
        expect(result.cards.count).to eq(0)
      end
    end
  end

  describe '.download_card_image' do
    context 'when download fails' do
      let(:card_data) do
        { id: 'test-123', name: 'Test Card', image_uris: { 'normal' => 'https://example.com/card.jpg' } }
      end

      before do
        allow(FileUtils).to receive(:mkdir_p)
        allow(File).to receive(:exist?).and_return(false)
      end

      it 'returns nil on HTTP error' do
        allow(HTTParty).to receive(:get).and_return(double(success?: false))
        result = described_class.download_card_image(card_data)
        expect(result).to be_nil
      end

      it 'returns nil on network timeout' do
        allow(HTTParty).to receive(:get).and_raise(Net::ReadTimeout)
        result = described_class.download_card_image(card_data)
        expect(result).to be_nil
      end

      it 'logs error on failure' do
        allow(HTTParty).to receive(:get).and_raise(Errno::ECONNREFUSED)
        expect(Rails.logger).to receive(:error).with(/Error downloading card image/)
        described_class.download_card_image(card_data)
      end
    end
  end

  describe '.download_card_image' do
    let(:card_data) do
      {
        id: 'test-123',
        name: 'Test Card',
        image_uris: { 'normal' => 'https://example.com/card.jpg' }
      }
    end

    before do
      allow(HTTParty).to receive(:get).and_return(
        double(success?: true, body: 'fake image data')
      )
      allow(File).to receive(:exist?).and_return(false)
      allow(File).to receive(:open).and_yield(double(write: true))
      allow(FileUtils).to receive(:mkdir_p)
    end

    it 'returns path with suffix when provided' do
      result = described_class.download_card_image(card_data, suffix: '_back')
      expect(result).to eq('card_images/test-123_back.jpg')
    end

    it 'returns path without suffix by default' do
      result = described_class.download_card_image(card_data)
      expect(result).to eq('card_images/test-123.jpg')
    end

    it 'returns nil when card_data is nil' do
      result = described_class.download_card_image(nil)
      expect(result).to be_nil
    end

    it 'returns nil when image_uris is missing' do
      result = described_class.download_card_image({ id: 'test', name: 'Test' })
      expect(result).to be_nil
    end

    context 'when image already exists' do
      before do
        allow(File).to receive(:exist?).and_return(true)
      end

      it 'returns existing path without downloading' do
        expect(HTTParty).not_to receive(:get)
        result = described_class.download_card_image(card_data)
        expect(result).to eq('card_images/test-123.jpg')
      end
    end
  end

  describe '.refresh_set' do
    let(:card_set) { create(:card_set, code: 'tst', name: 'Test Set') }

    before do
      allow(described_class).to receive(:fetch_set_details).and_return({ 'card_count' => 2, 'name' => 'Test Set' })
    end

    context 'when cards exist with missing images' do
      let!(:card_with_image) do
        create(:card, card_set: card_set, name: 'Card With Image', image_path: 'card_images/abc.jpg')
      end
      let!(:card_without_image) do
        create(:card, card_set: card_set, name: 'Card Without Image', image_path: nil)
      end

      before do
        # Mock fetch_cards_for_set to return data for existing cards
        allow(described_class).to receive(:fetch_cards_for_set).and_return([
          { id: card_with_image.id, name: 'Card With Image', image_uris: '{}' },
          { id: card_without_image.id, name: 'Card Without Image', image_uris: '{}' }
        ])
      end

      it 'queues image download only for cards missing images' do
        expect(DownloadCardImagesJob).to receive(:perform_later).with(card_without_image.id).once
        expect(DownloadCardImagesJob).not_to receive(:perform_later).with(card_with_image.id)

        result = described_class.refresh_set(card_set)
        expect(result[:images_queued]).to eq(1)
      end

      it 'returns count of images queued' do
        allow(DownloadCardImagesJob).to receive(:perform_later)

        result = described_class.refresh_set(card_set)
        expect(result[:images_queued]).to eq(1)
        expect(result[:updated]).to eq(2)
        expect(result[:added]).to eq(0)
      end
    end

    context 'when new cards are added' do
      before do
        allow(described_class).to receive(:fetch_cards_for_set).and_return([
          { id: 'new-card-id', name: 'New Card', image_uris: '{}' }
        ])
      end

      it 'queues image download for new cards' do
        expect(DownloadCardImagesJob).to receive(:perform_later).once

        result = described_class.refresh_set(card_set)
        expect(result[:added]).to eq(1)
        expect(result[:images_queued]).to eq(1)
      end
    end

    context 'when all cards already have images' do
      let!(:card_with_image) do
        create(:card, card_set: card_set, name: 'Complete Card', image_path: 'card_images/complete.jpg')
      end

      before do
        allow(described_class).to receive(:fetch_cards_for_set).and_return([
          { id: card_with_image.id, name: 'Complete Card', image_uris: '{}' }
        ])
      end

      it 'does not queue any image downloads' do
        expect(DownloadCardImagesJob).not_to receive(:perform_later)

        result = described_class.refresh_set(card_set)
        expect(result[:images_queued]).to eq(0)
      end
    end

    context 'when Scryfall API fails' do
      before do
        allow(described_class).to receive(:fetch_cards_for_set).and_return([])
      end

      it 'returns error with images_queued as 0' do
        result = described_class.refresh_set(card_set)
        expect(result[:error]).to be_present
        expect(result[:images_queued]).to eq(0)
      end
    end
  end

  describe '.refresh_card_images' do
    let(:card) { create(:card, image_uris: { normal: 'https://example.com/old.jpg' }.to_json) }
    let(:card_url) { "https://api.scryfall.com/cards/#{card.scryfall_id}" }

    it 'stores the image addresses Scryfall returns' do
      stub_request(:get, card_url).to_return(
        status: 200,
        body: { image_uris: { normal: 'https://example.com/new.jpg' } }.to_json,
        headers: { 'Content-Type' => 'application/json' }
      )

      expect(described_class.refresh_card_images(card)).to be(true)
      expect(JSON.parse(card.reload.image_uris)).to eq('normal' => 'https://example.com/new.jpg')
    end

    it 'returns false and keeps the addresses when Scryfall answers with an error' do
      stub_request(:get, card_url).to_return(status: 404)

      expect(described_class.refresh_card_images(card)).to be(false)
      expect(JSON.parse(card.reload.image_uris)).to eq('normal' => 'https://example.com/old.jpg')
    end

    it 'returns false when the request times out' do
      stub_request(:get, card_url).to_timeout

      expect(described_class.refresh_card_images(card)).to be(false)
    end

    it 'returns false when the connection breaks off' do
      stub_request(:get, card_url).to_raise(Net::HTTPBadResponse)

      expect(described_class.refresh_card_images(card)).to be(false)
    end
  end
end
