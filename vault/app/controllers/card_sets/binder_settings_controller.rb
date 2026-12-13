# frozen_string_literal: true

# Saves how a set is laid out in the binder view
class CardSets::BinderSettingsController < CardSets::BaseController
  def update
    if @card_set.update(binder_settings_params)
      respond_to do |format|
        format.json { render json: { success: true, message: "Binder settings saved" } }
        format.html { redirect_to card_set_path(@card_set, view_type: "binder"), notice: "Binder settings saved" }
      end
    else
      respond_to do |format|
        format.json { render json: { success: false, errors: @card_set.errors.full_messages }, status: :unprocessable_content }
        format.html { redirect_to card_set_path(@card_set, view_type: "binder"), alert: "Failed to save binder settings" }
      end
    end
  end

  private

  def binder_settings_params
    params.permit(:binder_rows, :binder_columns, :binder_sort_field, :binder_sort_direction, :include_subsets, :binder_pages_per_binder)
  end
end
