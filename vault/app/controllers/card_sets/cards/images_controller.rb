# frozen_string_literal: true

# Queues the download of one card's image
class CardSets::Cards::ImagesController < CardSets::BaseController
  def create
    card = @card_set.cards.find_by(id: params[:card_id])
    return render json: { success: false, error: "Card not found" }, status: :not_found unless card

    if card.image_path.present?
      return render json: { success: true, message: "Image already downloaded", image_path: card.image_path }
    end

    refresh_image_uris(card)

    # A short delay, so the update above is committed before Sidekiq reads the card
    DownloadCardImagesJob.set(wait: 1.second).perform_later(card.id)

    render json: { success: true, message: "Image download queued for #{card.name}" }
  end

  private

  # The image addresses may have changed since the set was downloaded
  def refresh_image_uris(card)
    response = HTTParty.get("https://api.scryfall.com/cards/#{card.scryfall_id}")
    return unless response.success?

    front_uris, back_uris = ScryfallService.extract_image_uris(response.parsed_response)
    card.update(
      image_uris: front_uris.present? ? front_uris.to_json : card.image_uris,
      back_image_uris: back_uris.present? ? back_uris.to_json : card.back_image_uris
    )
  end
end
