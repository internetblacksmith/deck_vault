# frozen_string_literal: true

# Imports card quantities for one set from an uploaded CSV file
class CardSets::CsvImportsController < CardSets::BaseController
  MAX_ERRORS_SHOWN = 3

  def create
    return redirect_to card_set_path(@card_set), alert: "Please select a CSV file to import" if params[:csv_file].blank?

    result = CsvImportService.new(@card_set, params[:csv_file].read).import

    if result.success
      message = "Imported #{result.imported.count} cards"
      message += ", skipped #{result.skipped.count}" if result.skipped.any?
      redirect_to card_set_path(@card_set), notice: message
    else
      message = "Import failed: #{result.errors.first(MAX_ERRORS_SHOWN).join(', ')}"
      message += "..." if result.errors.count > MAX_ERRORS_SHOWN
      redirect_to card_set_path(@card_set), alert: message
    end
  end
end
