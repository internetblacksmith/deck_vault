# frozen_string_literal: true

# Queues the download of every image a set is still missing
class CardSets::ImageDownloadsController < CardSets::BaseController
  def create
    cards = @card_set.cards.where(image_path: nil)
    count = cards.count
    return respond_with_notice("All images already downloaded") if count.zero?

    cards.each do |card|
      refresh_image_uris(card)
      DownloadCardImagesJob.perform_later(card.id)
    end
    @card_set.update(download_status: :downloading)

    respond_with_notice("Retrying download for #{count} images", html_suffix: "...")
  end

  private

  # The image addresses may have changed since the set was downloaded
  def refresh_image_uris(card)
    response = HTTParty.get("https://api.scryfall.com/cards/#{card.scryfall_id}")
    return unless response.success?

    image_uris = ScryfallService.extract_image_uris(response.parsed_response)
    card.update(image_uris: image_uris.to_json) if image_uris
  end

  def respond_with_notice(message, html_suffix: "")
    respond_to do |format|
      format.json { render json: { success: true, message: message } }
      format.html { redirect_to card_set_path(@card_set), notice: "#{message}#{html_suffix}" }
    end
  end
end
