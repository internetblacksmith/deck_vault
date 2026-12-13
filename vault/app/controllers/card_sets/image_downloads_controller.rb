# frozen_string_literal: true

# Queues the download of every image a set is still missing
class CardSets::ImageDownloadsController < CardSets::BaseController
  def create
    cards = @card_set.cards.where(image_path: nil)
    count = cards.count
    return respond_with_notice("All images already downloaded") if count.zero?

    # The image addresses may have changed since the set was downloaded. The
    # job asks Scryfall for them, so this request does not wait on one
    # Scryfall call per card.
    cards.ids.each { |card_id| DownloadCardImagesJob.perform_later(card_id, refresh_addresses: true) }
    @card_set.update(download_status: :downloading)

    respond_with_notice("Retrying download for #{count} images", html_suffix: "...")
  end

  private

  def respond_with_notice(message, html_suffix: "")
    respond_to do |format|
      format.json { render json: { success: true, message: message } }
      format.html { redirect_to card_set_path(@card_set), notice: "#{message}#{html_suffix}" }
    end
  end
end
