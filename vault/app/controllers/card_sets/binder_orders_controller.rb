# frozen_string_literal: true

# Puts the related sets of a binder back in the standard order
class CardSets::BinderOrdersController < CardSets::BaseController
  def update
    @card_set.use_standard_binder_order

    redirect_to card_set_path(@card_set, view_type: "binder", binder_settings: "open"), notice: "Sets put in the standard order"
  end
end
