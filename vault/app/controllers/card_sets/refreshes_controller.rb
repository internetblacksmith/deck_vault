# frozen_string_literal: true

# Fetches the set from Scryfall again: adds new cards and updates existing ones
class CardSets::RefreshesController < CardSets::BaseController
  def create
    result = ScryfallService.refresh_set(@card_set)

    if result[:error]
      respond_to do |format|
        format.json { render json: { success: false, error: result[:error] }, status: :unprocessable_content }
        format.html { redirect_to card_set_path(@card_set), alert: "Refresh failed: #{result[:error]}" }
      end
    else
      message = summary(result)
      respond_to do |format|
        format.json { render json: { success: true, **result.slice(:added, :updated, :images_queued), message: message } }
        format.html { redirect_to card_set_path(@card_set), notice: message }
      end
    end
  end

  private

  def summary(result)
    message = "Refresh complete: #{result[:added]} new cards added"
    message += ", #{result[:updated]} cards updated" if result[:updated].positive?
    message += ", #{result[:images_queued]} images queued for download" if result[:images_queued].positive?
    message
  end
end
