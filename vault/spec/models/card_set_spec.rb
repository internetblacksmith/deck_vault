require 'rails_helper'

RSpec.describe CardSet, type: :model do
  # Associations
  describe 'associations' do
    it { is_expected.to have_many(:cards).dependent(:destroy) }
    it { is_expected.to have_many(:child_sets).class_name('CardSet') }
    it { is_expected.to belong_to(:parent_set).class_name('CardSet').optional }
  end

  describe 'parent/child relationships' do
    let!(:parent_set) { create(:card_set, code: 'MAIN', name: 'Main Set') }
    let!(:child_set1) { create(:card_set, code: 'PROMO', name: 'Promos', parent_set_code: 'MAIN') }
    let!(:child_set2) { create(:card_set, code: 'TOKEN', name: 'Tokens', parent_set_code: 'MAIN') }

    describe '#child_sets' do
      it 'returns all sets with matching parent_set_code' do
        expect(parent_set.child_sets).to include(child_set1, child_set2)
      end

      it 'returns empty array when no children exist' do
        standalone = create(:card_set, code: 'SOLO', name: 'Solo Set')
        expect(standalone.child_sets).to be_empty
      end
    end

    describe '#parent_set' do
      it 'returns the parent set based on parent_set_code' do
        # Reload with parent association to avoid strict loading
        child = CardSet.includes(:parent_set).find(child_set1.id)
        expect(child.parent_set).to eq(parent_set)
      end

      it 'returns nil when no parent exists' do
        parent = CardSet.includes(:parent_set).find(parent_set.id)
        expect(parent.parent_set).to be_nil
      end
    end
  end

  # Validations
  describe 'validations' do
    subject { build(:card_set) }

    it { is_expected.to validate_presence_of(:code) }
    it { is_expected.to validate_presence_of(:name) }
    it { is_expected.to validate_uniqueness_of(:code).case_insensitive }

    it 'stores a code in lower case, without the spaces around it' do
      expect(build(:card_set, code: ' DOM ').code).to eq('dom')
    end

    it 'finds a set by its code in capitals' do
      card_set = create(:card_set, code: 'dom')

      expect(CardSet.find_by(code: 'DOM')).to eq(card_set)
    end

    it 'refuses a second set whose code differs only in capitals' do
      create(:card_set, code: 'dom')

      expect(build(:card_set, code: 'DOM')).not_to be_valid
    end

    it 'refuses a code that is not letters and digits' do
      expect(build(:card_set, code: '../cards')).not_to be_valid
      expect(build(:card_set, code: 'dom or set:m19')).not_to be_valid
      expect(build(:card_set, code: 'p22')).to be_valid
    end

    it 'stores the code of the parent set in lower case' do
      expect(build(:card_set, parent_set_code: 'KHM').parent_set_code).to eq('khm')
    end

    context 'when code is missing' do
      before { subject.code = nil }
      it { is_expected.not_to be_valid }
    end

    context 'when name is missing' do
      before { subject.name = nil }
      it { is_expected.not_to be_valid }
    end

    context 'when code already exists' do
      before do
        create(:card_set, code: 'SET1')
        subject.code = 'SET1'
      end

      it { is_expected.not_to be_valid }
    end

    context 'when all required fields are present' do
      subject { build(:card_set, code: 'TST', name: 'Test Set') }
      it { is_expected.to be_valid }
    end
  end

  # Enum
  describe 'download_status enum' do
    it 'has expected enum values' do
      expect(CardSet.download_statuses).to eq({
        'pending' => 'pending',
        'downloading' => 'downloading',
        'completed' => 'completed',
        'failed' => 'failed'
      })
    end

    it 'defaults to pending' do
      card_set = CardSet.new
      expect(card_set.download_status).to eq('pending')
    end
  end

  # Methods
  describe '#download_progress_percentage' do
    context 'when card_count is nil' do
      subject { create(:card_set, card_count: nil, images_downloaded: 0) }

      it 'returns 0' do
        expect(subject.download_progress_percentage).to eq(0)
      end
    end

    context 'when card_count is zero' do
      subject { create(:card_set, card_count: 0, images_downloaded: 0) }

      it 'returns 0' do
        expect(subject.download_progress_percentage).to eq(0)
      end
    end

    context 'when all images are downloaded' do
      subject { create(:card_set, card_count: 100, images_downloaded: 100) }

      it 'returns 100.0' do
        expect(subject.download_progress_percentage).to eq(100.0)
      end
    end

    context 'when half the images are downloaded' do
      subject { create(:card_set, card_count: 100, images_downloaded: 50) }

      it 'returns 50.0' do
        expect(subject.download_progress_percentage).to eq(50.0)
      end
    end

    context 'when only one image is downloaded' do
      subject { create(:card_set, card_count: 100, images_downloaded: 1) }

      it 'returns 1.0' do
        expect(subject.download_progress_percentage).to eq(1.0)
      end
    end

    context 'when images_downloaded is 33 out of 100' do
      subject { create(:card_set, card_count: 100, images_downloaded: 33) }

      it 'returns 33.0' do
        expect(subject.download_progress_percentage).to eq(33.0)
      end
    end

    context 'when calculation results in decimal' do
      subject { create(:card_set, card_count: 3, images_downloaded: 1) }

      it 'rounds to 2 decimal places' do
        expect(subject.download_progress_percentage).to eq(33.33)
      end
    end
  end

  describe '#all_images_downloaded?' do
    context 'when images_downloaded equals card_count' do
      subject { create(:card_set, card_count: 100, images_downloaded: 100) }

      it 'returns true' do
        expect(subject.all_images_downloaded?).to be(true)
      end
    end

    context 'when images_downloaded is less than card_count' do
      subject { create(:card_set, card_count: 100, images_downloaded: 99) }

      it 'returns false' do
        expect(subject.all_images_downloaded?).to be(false)
      end
    end

    context 'when images_downloaded exceeds card_count' do
      subject { create(:card_set, card_count: 100, images_downloaded: 101) }

      it 'returns true' do
        expect(subject.all_images_downloaded?).to be(true)
      end
    end

    context 'when both are zero' do
      subject { create(:card_set, card_count: 0, images_downloaded: 0) }

      it 'returns true' do
        expect(subject.all_images_downloaded?).to be(true)
      end
    end
  end

  describe '#cards_count' do
    subject { create(:card_set, card_count: 10) }

    context 'when cards are already loaded' do
      before do
        create_list(:card, 5, card_set: subject)
        # Disable strict loading for this test since we're testing pre-loaded behavior
        subject.strict_loading!(false)
        subject.reload
        subject.cards.load
      end

      it 'returns card count from loaded association' do
        expect(subject.cards_count).to eq(5)
      end
    end

    context 'when cards are not loaded' do
      before { create_list(:card, 5, card_set: subject) }

      it 'returns card count from database' do
        fresh_set = CardSet.find(subject.id)
        expect(fresh_set.cards_count).to eq(5)
      end
    end

    context 'when there are no cards' do
      it 'returns 0' do
        expect(subject.cards_count).to eq(0)
      end
    end
  end

  describe 'sets under a related set' do
    let!(:main) { create(:card_set, code: 'trk', include_subsets: true) }
    let!(:tokens) { create(:card_set, code: 'ttrk', set_type: 'token', parent_set_code: 'trk') }
    let!(:commander) { create(:card_set, code: 'trc', set_type: 'commander', parent_set_code: 'trk') }
    let!(:commander_tokens) { create(:card_set, code: 'ttrc', set_type: 'token', parent_set_code: 'trc') }
    let!(:commander_art) { create(:card_set, code: 'atrc', set_type: 'memorabilia', parent_set_code: 'trc') }

    it 'lists every set under the main set, each followed by the sets under it' do
      expect(main.related_sets.map(&:code)).to eq(%w[ttrk trc ttrc atrc])
      expect(commander.related_sets.map(&:code)).to eq(%w[ttrc atrc])
    end

    it 'finds the main set from any depth' do
      expect(commander_art.main_set).to eq(main)
      expect(main.main_set).to eq(main)
    end

    it 'keeps them after their parent in the standard order' do
      main.use_standard_binder_order

      expect(main.related_sets.map(&:code)).to eq(%w[trc ttrc atrc ttrk])
    end

    it 'clears their placement markers with the main set' do
      card = create(:card, card_set: commander_art)
      create(:collection_card, card: card, quantity: 1, needs_placement_at: Time.current)

      expect(main.clear_placement_markers).to eq(1)
    end

    it 'survives sets that name each other as parent' do
      main.update_columns(parent_set_code: 'trc')

      expect(main.related_sets.map(&:code)).to eq(%w[ttrk trc ttrc atrc])
      expect(commander.main_set).to be_a(CardSet)
    end
  end

  describe '#move_in_binder' do
    let(:parent) { create(:card_set) }
    let!(:first) { create(:card_set, parent_set_code: parent.code) }
    let!(:second) { create(:card_set, parent_set_code: parent.code) }
    let!(:third) { create(:card_set, parent_set_code: parent.code) }

    def order = parent.child_sets.in_binder_order.to_a

    it 'starts in the order the sets were downloaded' do
      expect(order).to eq([ first, second, third ])
    end

    it 'moves a set up and gives every related set a place' do
      expect(third.move_in_binder(:up)).to be(true)

      expect(order).to eq([ first, third, second ])
      expect(order.map(&:binder_position)).to eq([ 1, 2, 3 ])
    end

    it 'moves a set down' do
      first.move_in_binder(:down)

      expect(order).to eq([ second, first, third ])
    end

    it 'puts a set downloaded later last' do
      third.move_in_binder(:up)
      late = create(:card_set, parent_set_code: parent.code)

      expect(order.last).to eq(late)
    end

    it 'refuses to move past either end or without a parent' do
      expect(first.move_in_binder(:up)).to be(false)
      expect(third.move_in_binder(:down)).to be(false)
      expect(parent.move_in_binder(:up)).to be(false)
      expect(order.map(&:binder_position)).to all(be_nil)
    end
  end

  describe '#use_standard_binder_order' do
    it 'orders related sets by type, then code, whatever order they were downloaded in' do
      parent = create(:card_set)
      codes = { 'ttrk' => 'token', 'atrk' => 'memorabilia', 'sds' => 'masterpiece', 'xtrk' => 'box', 'ptrk' => 'promo', 'trc' => 'commander' }
      codes.each { |code, type| create(:card_set, code: code, set_type: type, parent_set_code: parent.code) }

      parent.use_standard_binder_order

      expect(parent.child_sets.in_binder_order.pluck(:code)).to eq(%w[trc sds xtrk ptrk ttrk atrk])
    end
  end

  describe '#mark_downloading' do
    it 'marks a set that still lacks images' do
      card_set = create(:card_set, download_status: :completed)
      create(:card, card_set: card_set, image_path: nil)

      expect(card_set.mark_downloading).to be_downloading
    end

    it 'leaves a set alone when a job finished it first' do
      card_set = create(:card_set, download_status: :pending)
      create(:card, card_set: card_set, image_path: 'card_images/done.jpg')
      CardSet.where(id: card_set.id).update_all(download_status: :completed)

      expect(card_set.mark_downloading).to be_completed
    end
  end

  describe '#needs_placement_count' do
    let(:card_set) { create(:card_set) }

    before do
      waiting, placed, = create_list(:card, 3, card_set: card_set)
      create(:collection_card, card: waiting, quantity: 1, needs_placement_at: Time.current)
      create(:collection_card, card: placed, quantity: 1)
    end

    it 'counts the cards waiting to be placed' do
      expect(card_set.needs_placement_count).to eq(1)
    end

    it 'gives the same count from preloaded cards' do
      loaded = described_class.includes(cards: :collection_card).find(card_set.id)

      expect(loaded.needs_placement_count).to eq(1)
    end
  end

  describe '#owned_cards_count' do
    subject { create(:card_set) }

    context 'when no cards have collection_card' do
      before { create_list(:card, 5, card_set: subject) }

      it 'returns 0' do
        expect(subject.owned_cards_count).to eq(0)
      end
    end

    context 'when some cards have collection_card' do
      before do
        create(:card, :with_collection_card, card_set: subject)
        create(:card, card_set: subject)
        create(:card, :with_collection_card, card_set: subject)
      end

      it 'returns count of owned cards' do
        expect(subject.owned_cards_count).to eq(2)
      end
    end

    context 'when all cards have collection_card' do
      before do
        5.times { create(:card, :with_collection_card, card_set: subject) }
      end

      it 'returns all card count' do
        expect(subject.owned_cards_count).to eq(5)
      end
    end

    context 'when cards are already loaded' do
      before do
        create(:card, :with_collection_card, card_set: subject)
        create(:card, card_set: subject)
        # Disable strict loading for this test since we're testing pre-loaded behavior
        subject.strict_loading!(false)
        subject.reload
        subject.cards.load
      end

      it 'uses loaded association' do
        expect(subject.cards_count).to eq(2)
        expect(subject.owned_cards_count).to eq(1)
      end
    end
  end

  # Timestamps
  describe 'timestamps' do
    subject { create(:card_set) }

    it { is_expected.to have_attributes(created_at: be_a(Time), updated_at: be_a(Time)) }

    it 'updates updated_at when modified' do
      original_updated_at = subject.updated_at
      sleep 0.1
      subject.update(name: 'Updated Name')
      expect(subject.updated_at).to be >= original_updated_at
    end
  end

  # Broadcasts
  describe 'broadcasts_to' do
    subject { create(:card_set) }

    it 'has broadcasts_to configuration' do
      # The model is configured to broadcast via Turbo Streams
      expect(CardSet).to respond_to(:broadcasts_to)
    end
  end

  # Set Type and Parent
  describe 'set_type and parent_set_code' do
    it 'allows set_type to be set' do
      card_set = create(:card_set, set_type: 'commander')
      expect(card_set.set_type).to eq('commander')
    end

    it 'allows parent_set_code to be set' do
      card_set = create(:card_set, parent_set_code: 'KHM')
      expect(card_set.parent_set_code).to eq('khm')
    end

    it 'allows set_type to be nil' do
      card_set = create(:card_set, set_type: nil)
      expect(card_set.set_type).to be_nil
    end

    it 'allows parent_set_code to be nil' do
      card_set = create(:card_set, parent_set_code: nil)
      expect(card_set.parent_set_code).to be_nil
    end
  end

  # Factory
  describe 'factory' do
    subject { build(:card_set) }

    it 'builds a valid card_set' do
      expect(subject).to be_valid
    end

    it 'has required attributes' do
      expect(subject.code).to be_present
      expect(subject.name).to be_present
    end

    it 'has default download_status' do
      expect(subject.download_status).to eq('completed')
    end

    it 'increments code sequentially' do
      set1 = create(:card_set)
      set2 = create(:card_set)
      expect(set2.code).not_to eq(set1.code)
    end

    it 'has default set_type as expansion' do
      expect(subject.set_type).to eq('expansion')
    end

    describe 'traits' do
      it 'creates a set with parent' do
        card_set = build(:card_set, :with_parent)
        expect(card_set.parent_set_code).to eq('parent')
      end

      it 'creates a core set' do
        card_set = build(:card_set, :core_set)
        expect(card_set.set_type).to eq('core')
      end

      it 'creates a commander set' do
        card_set = build(:card_set, :commander)
        expect(card_set.set_type).to eq('commander')
      end

      it 'creates a promo set' do
        card_set = build(:card_set, :promo)
        expect(card_set.set_type).to eq('promo')
      end
    end
  end

  describe "binder layout validations" do
    let(:card_set) { build(:card_set) }

    it "accepts a grid from 1 to 6 rows and columns" do
      card_set.assign_attributes(binder_rows: 1, binder_columns: 6)

      expect(card_set).to be_valid
    end

    it "rejects a grid with no rows" do
      card_set.binder_rows = 0

      expect(card_set).not_to be_valid
      expect(card_set.errors[:binder_rows]).to be_present
    end

    it "rejects a grid with more than 6 columns" do
      card_set.binder_columns = 1_000_000

      expect(card_set).not_to be_valid
      expect(card_set.errors[:binder_columns]).to be_present
    end

    it "rejects a negative number of pages per binder" do
      card_set.binder_pages_per_binder = -1

      expect(card_set).not_to be_valid
    end

    it "accepts no grid and no pages per binder, so the defaults apply" do
      card_set.assign_attributes(binder_rows: nil, binder_columns: nil, binder_pages_per_binder: nil)

      expect(card_set).to be_valid
    end
  end

  describe 'database constraints' do
    it 'refuses a second set with the same code even when validation is skipped' do
      create(:card_set, code: 'dup')

      expect { build(:card_set, code: 'dup').save(validate: false) }
        .to raise_error(ActiveRecord::RecordNotUnique)
    end
  end
end
