# frozen_string_literal: true

require "rails_helper"

RSpec.describe ApplicationHelper, type: :helper do
  describe "#nav_link" do
    def link_for(controller_path)
      allow(helper).to receive(:controller_path).and_return(controller_path)
      helper.nav_link("Sets", "/card_sets", "card_sets", "collection")
    end

    it "marks the link as the current page for a controller it names" do
      expect(link_for("card_sets")).to include('aria-current="page"')
    end

    it "marks the link for a controller under one it names" do
      expect(link_for("card_sets/refreshes")).to include('aria-current="page"')
    end

    it "leaves the link unmarked on other pages" do
      expect(link_for("card_sets_archive")).not_to include("aria-current")
      expect(link_for("chat")).to eq('<a class="app-nav-link" href="/card_sets">Sets</a>')
    end
  end
end
