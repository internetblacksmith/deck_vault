# frozen_string_literal: true

require "rails_helper"

RSpec.describe CollectionRestore do
  subject(:restore) { described_class.new }

  let(:card) { create(:card) }

  def backup(*entries) = { version: 1, collection: entries }.to_json

  it "sets the owned quantities of each card in the backup" do
    create(:collection_card, card: card, quantity: 9, foil_quantity: 9)

    restore.add("backup.json", backup({ card_id: card.id, quantity: 2, foil_quantity: 1 }))

    expect(restore).to have_attributes(imported: 1, skipped: 0, errors: [])
    expect(card.reload.collection_card).to have_attributes(quantity: 2, foil_quantity: 1)
  end

  it "skips a card that is not in the database" do
    restore.add("backup.json", backup({ card_id: "missing", quantity: 1, foil_quantity: 0 }))

    expect(restore).to have_attributes(imported: 0, skipped: 1, errors: [])
  end

  it "skips an entry that is malformed or has a quantity that is not valid" do
    restore.add("backup.json", backup(
      "not an entry",
      { card_id: card.id, quantity: -1, foil_quantity: 0 },
      { card_id: card.id, quantity: { nested: 1 } },
      { card_id: [ card.id ], quantity: 1 }
    ))

    expect(restore).to have_attributes(imported: 0, skipped: 4, errors: [])
    expect(CollectionCard.count).to eq(0)
  end

  it "skips a quantity too large to be a number and restores the rest" do
    other = create(:card)
    json = %({"collection":[{"card_id":"#{card.id}","quantity":1e400},{"card_id":"#{other.id}","quantity":2}]})

    restore.add("backup.json", json)

    expect(restore).to have_attributes(imported: 1, skipped: 1, errors: [])
    expect(CollectionCard.find_by(card: other).quantity).to eq(2)
  end

  it "adds up several files" do
    other = create(:card)

    restore.add("a.json", backup({ card_id: card.id, quantity: 1, foil_quantity: 0 }))
    restore.add("b.json", backup({ card_id: other.id, quantity: 0, foil_quantity: 1 }, { card_id: "missing", quantity: 1 }))

    expect(restore).to have_attributes(imported: 2, skipped: 1)
  end

  it "reports a file that is not JSON" do
    restore.add("broken.json", "{ not json")

    expect(restore.errors).to eq([ "broken.json: Invalid JSON file" ])
  end

  it "reports JSON that is not a backup" do
    restore.add("list.json", "[1, 2]")
    restore.add("other.json", { collection: "nope" }.to_json)

    expect(restore.errors).to eq([ "list.json: Invalid backup file format", "other.json: Invalid backup file format" ])
  end
end
