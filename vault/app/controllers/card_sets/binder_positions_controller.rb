# frozen_string_literal: true

# Moves a related set up or down among the sets that share its parent's binder
class CardSets::BinderPositionsController < CardSets::BaseController
  DIRECTIONS = %w[up down].freeze

  def update
    main_set = CardSet.find_by(code: @card_set.parent_set_code) || @card_set
    binder = card_set_path(main_set, view_type: "binder", binder_settings: "open")

    if DIRECTIONS.include?(params[:direction]) && @card_set.move_in_binder(params[:direction])
      redirect_to binder, notice: "#{@card_set.name} moved #{params[:direction]}"
    else
      redirect_to binder, alert: "#{@card_set.name} cannot be moved there"
    end
  end
end
