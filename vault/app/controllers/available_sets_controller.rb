# frozen_string_literal: true

# The sets Scryfall offers, grouped under their parent set, each marked with
# whether it is already downloaded. Loaded by the set list page.
class AvailableSetsController < ApplicationController
  def index
    downloaded_ids = CardSet.pluck(:code, :id).to_h
    groups = ScryfallService.group_sets(ScryfallService.fetch_sets)

    render json: groups.map { |group|
      with_download_status(group, downloaded_ids).merge(
        children: group[:children].map { |child| with_download_status(child, downloaded_ids) }
      )
    }
  end

  private

  def with_download_status(set, downloaded_ids)
    id = downloaded_ids[set[:code]]

    { **set, downloaded: id.present?, downloaded_id: id }
  end
end
