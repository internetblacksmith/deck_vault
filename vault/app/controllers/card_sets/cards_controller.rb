# frozen_string_literal: true

# Changes what is owned of one card of a set
class CardSets::CardsController < CardSets::BaseController
  before_action :set_card

  def update
    collection_card = @card.collection_card || CollectionCard.new(card: @card)

    if ActiveModel::Type::Boolean.new.cast(params[:clear_needs_placement])
      clear_needs_placement(collection_card)
    else
      update_quantities(collection_card)
    end
  end

  private

  def set_card
    @card = @card_set.cards.find(params[:id])
  rescue ActiveRecord::RecordNotFound
    render turbo_stream: turbo_stream.replace("card-row-#{params[:id]}",
      partial: "card_sets/error", locals: { errors: "Card not found" }), status: :not_found
  end

  def clear_needs_placement(collection_card)
    collection_card.needs_placement_at = nil

    if collection_card.save
      respond_to do |format|
        format.json { render json: { success: true } }
        format.html { redirect_to card_set_path(@card_set) }
      end
    else
      respond_to do |format|
        format.json { render json: { success: false, errors: collection_card.errors.full_messages }, status: :unprocessable_content }
      end
    end
  end

  def update_quantities(collection_card)
    collection_card.assign_attributes(
      quantity: params[:quantity].to_i,
      foil_quantity: params[:foil_quantity].to_i,
      notes: params[:notes]
    )

    if collection_card.save
      render turbo_stream: turbo_stream.replace("card-row-#{@card.id}",
        partial: "card_sets/card_row", locals: { card: @card, view_type: "table", card_set: @card_set })
    else
      render turbo_stream: turbo_stream.replace("card-row-#{@card.id}",
        partial: "card_sets/error", locals: { errors: collection_card.errors }), status: :unprocessable_content
    end
  end
end
