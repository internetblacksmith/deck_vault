# frozen_string_literal: true

# Clears the "needs placement" markers of a set once the cards are in the binder
class CardSets::PlacementMarkersController < CardSets::BaseController
  def destroy
    count = @card_set.clear_placement_markers

    respond_to do |format|
      format.json { render json: { success: true, cleared: count } }
      format.html { redirect_to card_set_path(@card_set, view_type: "binder"), notice: "#{count} #{'card'.pluralize(count)} marked as placed" }
    end
  end
end
