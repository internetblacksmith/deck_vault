# frozen_string_literal: true

require "rails_helper"

RSpec.describe Library do
  def codes(volumes) = volumes.map { |volume| [ volume.main.code, volume.related.map(&:code) ] }

  it "puts related sets under their main set, newest main set first" do
    old = create(:card_set, code: "old", released_at: Date.new(2025, 1, 1))
    create(:card_set, code: "pold", parent_set_code: "old")
    create(:card_set, code: "new", released_at: Date.new(2026, 1, 1))
    create(:card_set, code: "tnew", parent_set_code: "new")

    expect(codes(described_class.new(CardSet.all).volumes)).to eq([ [ "new", [ "tnew" ] ], [ old.code, [ "pold" ] ] ])
  end

  it "lists related sets in binder order, each followed by the sets under it" do
    create(:card_set, code: "trk")
    create(:card_set, code: "sds", parent_set_code: "trk")
    commander = create(:card_set, code: "trc", parent_set_code: "trk")
    create(:card_set, code: "ttrc", parent_set_code: "trc")
    commander.move_in_binder(:up)

    expect(codes(described_class.new(CardSet.all).volumes)).to eq([ [ "trk", %w[trc ttrc sds] ] ])
  end

  it "shows a set as a main set when its parent is not downloaded" do
    create(:card_set, code: "ptla", parent_set_code: "tla")

    expect(codes(described_class.new(CardSet.all).volumes)).to eq([ [ "ptla", [] ] ])
  end
end
