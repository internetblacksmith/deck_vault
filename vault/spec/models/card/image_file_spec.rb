require 'rails_helper'

RSpec.describe Card::ImageFile do
  let(:directory) { Pathname.new(Dir.mktmpdir) }
  let(:card) do
    build(:card, image_uris: { normal: 'https://example.com/front.jpg' }.to_json,
                 back_image_uris: { normal: 'https://example.com/back.jpg' }.to_json).tap { |card| card.id = 'test-123' }
  end

  before { stub_const('Card::ImageFile::DIRECTORY', directory) }
  after { FileUtils.remove_entry(directory) }

  describe '#download' do
    it 'saves the front image and returns the path a card stores' do
      stub_request(:get, 'https://example.com/front.jpg').to_return(status: 200, body: 'front bytes')

      expect(described_class.new(card, :front).download).to eq('card_images/test-123.jpg')
      expect(directory.join('test-123.jpg').binread).to eq('front bytes')
    end

    it 'saves the back image under its own name' do
      stub_request(:get, 'https://example.com/back.jpg').to_return(status: 200, body: 'back bytes')

      expect(described_class.new(card, :back).download).to eq('card_images/test-123_back.jpg')
      expect(directory.join('test-123_back.jpg').binread).to eq('back bytes')
    end

    it 'creates the folder when it is missing' do
      FileUtils.remove_entry(directory)
      stub_request(:get, 'https://example.com/front.jpg').to_return(status: 200, body: 'front bytes')

      described_class.new(card, :front).download

      expect(directory.join('test-123.jpg')).to exist
      directory.mkpath
    end

    it 'does not download an image that is already on disk' do
      directory.join('test-123.jpg').binwrite('kept')

      expect(described_class.new(card, :front).download).to eq('card_images/test-123.jpg')
      expect(directory.join('test-123.jpg').binread).to eq('kept')
      expect(a_request(:get, 'https://example.com/front.jpg')).not_to have_been_made
    end

    it 'returns nil when the card has no address for that face' do
      card.back_image_uris = nil

      expect(described_class.new(card, :back).download).to be_nil
    end

    it 'returns nil when the card has no address of the normal size' do
      card.image_uris = { small: 'https://example.com/small.jpg' }.to_json

      expect(described_class.new(card, :front).download).to be_nil
    end

    it 'returns nil and saves nothing when the server refuses' do
      stub_request(:get, 'https://example.com/front.jpg').to_return(status: 404, body: 'Not found')

      expect(described_class.new(card, :front).download).to be_nil
      expect(directory.children).to be_empty
    end

    it 'returns nil and logs the error when the request times out' do
      stub_request(:get, 'https://example.com/front.jpg').to_timeout
      allow(Rails.logger).to receive(:error)

      expect(described_class.new(card, :front).download).to be_nil
      expect(Rails.logger).to have_received(:error).with(/Error downloading card image test-123\.jpg/)
    end

    it 'returns nil when the connection is refused' do
      stub_request(:get, 'https://example.com/front.jpg').to_raise(Errno::ECONNREFUSED)

      expect(described_class.new(card, :front).download).to be_nil
    end
  end

  describe '.download' do
    it 'downloads the face asked for' do
      stub_request(:get, 'https://example.com/back.jpg').to_return(status: 200, body: 'back bytes')

      expect(described_class.download(card, :back)).to eq('card_images/test-123_back.jpg')
    end
  end

  it 'refuses a face that is neither front nor back' do
    expect { described_class.new(card, :side) }.to raise_error(KeyError)
  end
end
