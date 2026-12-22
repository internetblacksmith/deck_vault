require 'rails_helper'

RSpec.describe Scryfall::Catalog do
  describe '#sets' do
    context 'when API call succeeds' do
      before do
        stub_request(:get, 'https://api.scryfall.com/sets')
          .to_return(
            status: 200,
            body: {
              data: [
                { code: 'lea', name: 'Limited Edition Alpha', released_at: '1993-08-05', card_count: 295, set_type: 'core', parent_set_code: nil },
                { code: 'leb', name: 'Limited Edition Beta', released_at: '1993-10-01', card_count: 302, set_type: 'core', parent_set_code: nil }
              ]
            }.to_json,
            headers: { 'Content-Type' => 'application/json' }
          )
      end

      it 'returns array of formatted sets' do
        result = described_class.new.sets
        expect(result.length).to eq(2)
        expect(result.first[:code]).to eq('lea')
        expect(result.first[:name]).to eq('Limited Edition Alpha')
      end

      it 'includes all set fields' do
        result = described_class.new.sets.first
        expect(result).to have_key(:code)
        expect(result).to have_key(:name)
        expect(result).to have_key(:released_at)
        expect(result).to have_key(:card_count)
        expect(result).to have_key(:set_type)
        expect(result).to have_key(:parent_set_code)
      end
    end

    context 'when API returns error' do
      before do
        stub_request(:get, 'https://api.scryfall.com/sets')
          .to_return(status: 500, body: 'Internal Server Error')
      end

      it 'returns empty array' do
        result = described_class.new.sets
        expect(result).to eq([])
      end
    end

    context 'when network error occurs' do
      before do
        stub_request(:get, 'https://api.scryfall.com/sets')
          .to_raise(SocketError.new('Network error'))
      end

      it 'returns empty array' do
        result = described_class.new.sets
        expect(result).to eq([])
      end

      it 'logs the error' do
        expect(Rails.logger).to receive(:error).with(/Error fetching sets/)
        described_class.new.sets
      end
    end
  end

  describe 'the attributes of a set' do
    def attributes_of(payload)
      described_class.new(client: instance_double(Scryfall::Client, sets: [ payload ])).sets.first
    end

    let(:set_data) do
      {
        'code' => 'lea',
        'name' => 'Limited Edition Alpha',
        'released_at' => '1993-08-05',
        'card_count' => 295,
        'scryfall_uri' => 'https://scryfall.com/sets/lea',
        'set_type' => 'core',
        'parent_set_code' => nil
      }
    end

    it 'formats set data with symbol keys' do
      result = attributes_of(set_data)
      expect(result[:code]).to eq('lea')
      expect(result[:name]).to eq('Limited Edition Alpha')
      expect(result[:released_at]).to eq('1993-08-05')
      expect(result[:card_count]).to eq(295)
      expect(result[:set_type]).to eq('core')
      expect(result[:parent_set_code]).to be_nil
    end

    context 'with child set' do
      let(:child_set_data) do
        {
          'code' => 'pcel',
          'name' => 'Celebration Cards',
          'released_at' => '1993-08-05',
          'card_count' => 1,
          'set_type' => 'promo',
          'parent_set_code' => 'lea'
        }
      end

      it 'includes parent_set_code' do
        result = attributes_of(child_set_data)
        expect(result[:parent_set_code]).to eq('lea')
      end
    end
  end

  describe '#grouped' do
    subject(:catalog) { described_class.new(client: instance_double(Scryfall::Client, sets: sets.map(&:stringify_keys))) }

    let(:sets) do
      [
        { code: 'lea', name: 'Alpha', parent_set_code: nil },
        { code: 'leb', name: 'Beta', parent_set_code: nil },
        { code: 'pcel', name: 'Alpha Promos', parent_set_code: 'lea' },
        { code: 'ptok', name: 'Alpha Tokens', parent_set_code: 'lea' }
      ]
    end

    it 'groups children under their parents' do
      result = catalog.grouped
      expect(result.length).to eq(2) # Only parent sets

      alpha = result.find { |s| s[:code] == 'lea' }
      expect(alpha[:children].length).to eq(2)
      expect(alpha[:children].map { |c| c[:code] }).to contain_exactly('pcel', 'ptok')
    end

    it 'includes parent set data in result' do
      result = catalog.grouped
      alpha = result.find { |s| s[:code] == 'lea' }
      expect(alpha[:name]).to eq('Alpha')
    end

    it 'returns empty children array for sets without children' do
      result = catalog.grouped
      beta = result.find { |s| s[:code] == 'leb' }
      expect(beta[:children]).to eq([])
    end
  end

  describe '#child_codes' do
    before do
      stub_request(:get, 'https://api.scryfall.com/sets')
        .to_return(
          status: 200,
          body: {
            data: [
              { code: 'lea', name: 'Alpha', parent_set_code: nil },
              { code: 'pcel', name: 'Alpha Promos', parent_set_code: 'lea' },
              { code: 'tlae', name: 'Alpha Tokens', parent_set_code: 'lea' },
              { code: 'leb', name: 'Beta', parent_set_code: nil }
            ]
          }.to_json,
          headers: { 'Content-Type' => 'application/json' }
        )
    end

    it 'returns codes of child sets' do
      result = described_class.new.child_codes('lea')
      expect(result).to contain_exactly('pcel', 'tlae')
    end

    it 'returns empty array for set without children' do
      result = described_class.new.child_codes('leb')
      expect(result).to eq([])
    end

    context 'when network error occurs' do
      before do
        stub_request(:get, 'https://api.scryfall.com/sets')
          .to_raise(SocketError.new('Error'))
      end

      it 'returns empty array' do
        result = described_class.new.child_codes('lea')
        expect(result).to eq([])
      end
    end
  end

  describe '#descendant_codes' do
    def stub_sets(sets)
      stub_request(:get, 'https://api.scryfall.com/sets')
        .to_return(status: 200, body: { data: sets }.to_json, headers: { 'Content-Type' => 'application/json' })
    end

    it 'returns the sets under a set at any depth, each child before the sets under it' do
      stub_sets([
        { code: 'trk', parent_set_code: nil }, { code: 'ttrc', parent_set_code: 'trc' },
        { code: 'trc', parent_set_code: 'trk' }, { code: 'sds', parent_set_code: 'trk' }, { code: 'tla', parent_set_code: nil }
      ])

      expect(described_class.new.descendant_codes('trk')).to eq(%w[trc ttrc sds])
    end

    it 'ends when sets name each other as parent' do
      stub_sets([ { code: 'aaa', parent_set_code: 'bbb' }, { code: 'bbb', parent_set_code: 'aaa' } ])

      expect(described_class.new.descendant_codes('aaa')).to eq(%w[bbb])
      expect(described_class.new.main_code('aaa')).to be_in(%w[aaa bbb])
    end

    it 'finds the main set a set is filed under, from any depth' do
      stub_sets([ { code: 'trk', parent_set_code: nil }, { code: 'trc', parent_set_code: 'trk' }, { code: 'ttrc', parent_set_code: 'trc' } ])
      catalog = described_class.new

      expect(%w[ttrc trc trk nope].map { |code| catalog.main_code(code) }).to eq(%w[trk trk trk nope])
    end
  end

  it 'asks Scryfall once, however often it is read' do
    request = stub_request(:get, 'https://api.scryfall.com/sets')
      .to_return(status: 200, body: { data: [ { code: 'lea', name: 'Alpha' } ] }.to_json, headers: { 'Content-Type' => 'application/json' })
    catalog = described_class.new

    catalog.sets
    catalog.grouped
    catalog.child_codes('lea')

    expect(request).to have_been_requested.once
  end
end
