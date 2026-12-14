require 'rails_helper'

RSpec.describe Scryfall::Client do
  subject(:client) { described_class.new }

  let(:json) { { 'Content-Type' => 'application/json' } }

  def stub_page(page, cards:, has_more:)
    stub_request(:get, 'https://api.scryfall.com/cards/search')
      .with(query: { q: 'set:tst unique:prints', page: page })
      .to_return(status: 200, body: { data: cards, has_more: has_more }.to_json, headers: json)
  end

  it 'names this app and asks for JSON, as the Scryfall terms require' do
    request = stub_request(:get, 'https://api.scryfall.com/sets')
      .with(headers: { 'User-Agent' => %r{\ADeckVault/}, 'Accept' => 'application/json' })
      .to_return(status: 200, body: { data: [] }.to_json, headers: json)

    client.sets

    expect(request).to have_been_requested
  end

  describe '#sets' do
    it 'returns the sets as Scryfall describes them' do
      stub_request(:get, 'https://api.scryfall.com/sets')
        .to_return(status: 200, body: { data: [ { code: 'tst', name: 'Test Set' } ] }.to_json, headers: json)

      expect(client.sets).to eq([ { 'code' => 'tst', 'name' => 'Test Set' } ])
    end

    it 'returns no sets when Scryfall refuses' do
      stub_request(:get, 'https://api.scryfall.com/sets').to_return(status: 500)

      expect(client.sets).to eq([])
    end

    it 'raises a network error for the caller to handle' do
      stub_request(:get, 'https://api.scryfall.com/sets').to_timeout

      expect { client.sets }.to raise_error(Timeout::Error)
    end

    it 'raises when the answer cannot be read' do
      stub_request(:get, 'https://api.scryfall.com/sets').to_return(status: 200, body: '{not json', headers: json)

      expect { client.sets }.to raise_error(JSON::ParserError)
    end
  end

  describe '#set' do
    it 'returns the set with this code' do
      stub_request(:get, 'https://api.scryfall.com/sets/tst')
        .to_return(status: 200, body: { code: 'tst', card_count: 3 }.to_json, headers: json)

      expect(client.set('tst')).to eq('code' => 'tst', 'card_count' => 3)
    end

    it 'returns nil for a set Scryfall does not know' do
      stub_request(:get, 'https://api.scryfall.com/sets/nope').to_return(status: 404)

      expect(client.set('nope')).to be_nil
    end

    it 'keeps a code with a slash in it inside the sets path' do
      request = stub_request(:get, 'https://api.scryfall.com/sets/..%2Fcards%2Fx').to_return(status: 404)

      client.set('../cards/x')

      expect(request).to have_been_requested
    end
  end

  describe '#card' do
    it 'returns the card with this id' do
      stub_request(:get, 'https://api.scryfall.com/cards/abc-123')
        .to_return(status: 200, body: { id: 'abc-123', name: 'Card' }.to_json, headers: json)

      expect(client.card('abc-123')).to eq('id' => 'abc-123', 'name' => 'Card')
    end

    it 'returns nil for a card Scryfall does not know' do
      stub_request(:get, 'https://api.scryfall.com/cards/abc-123').to_return(status: 404)

      expect(client.card('abc-123')).to be_nil
    end
  end

  describe '#cards_in_set' do
    before { allow(client).to receive(:sleep) }

    it 'returns the cards of a set that fits on one page, without a pause' do
      stub_page(1, cards: [ { id: 'card-1' } ], has_more: false)

      expect(client.cards_in_set('tst')).to eq([ { 'id' => 'card-1' } ])
      expect(client).not_to have_received(:sleep)
    end

    it 'reads every page, with one pause between two pages' do
      stub_page(1, cards: [ { id: 'card-1' } ], has_more: true)
      stub_page(2, cards: [ { id: 'card-2' } ], has_more: false)

      expect(client.cards_in_set('tst').pluck('id')).to eq(%w[card-1 card-2])
      expect(client).to have_received(:sleep).with(0.1).once
    end

    it 'returns the cards read so far when Scryfall refuses a later page' do
      stub_page(1, cards: [ { id: 'card-1' } ], has_more: true)
      stub_request(:get, 'https://api.scryfall.com/cards/search')
        .with(query: { q: 'set:tst unique:prints', page: 2 }).to_return(status: 503)

      expect(client.cards_in_set('tst').pluck('id')).to eq(%w[card-1])
    end

    it 'returns no cards for a set Scryfall does not know' do
      stub_request(:get, 'https://api.scryfall.com/cards/search')
        .with(query: { q: 'set:nope unique:prints', page: 1 }).to_return(status: 404)

      expect(client.cards_in_set('nope')).to eq([])
    end
  end
end
