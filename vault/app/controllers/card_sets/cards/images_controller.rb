# frozen_string_literal: true

# Queues the download of one card's image
class CardSets::Cards::ImagesController < CardSets::BaseController
  def create
    card = @card_set.cards.find_by(id: params[:card_id])
    return render json: { success: false, error: "Card not found" }, status: :not_found unless card

    if card.image_path.present?
      return render json: { success: true, message: "Image already downloaded", image_path: card.image_path }
    end

    # The image addresses may have changed since the set was downloaded
    ScryfallService.refresh_card_images(card)

    # A short delay, so the update above is committed before Sidekiq reads the card
    DownloadCardImagesJob.set(wait: 1.second).perform_later(card.id)

    render json: { success: true, message: "Image download queued for #{card.name}" }
  end
end
