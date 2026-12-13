# frozen_string_literal: true

# Imports a Delver Lens .dlens backup (a SQLite file). These files often lack
# Scryfall ids, so the CSV import is the recommended one.
class Collection::DelverImportsController < Collection::BaseController
  def create
    unless params[:dlens_file].present?
      redirect_to card_sets_path, alert: "Please select a .dlens backup file to import"
      return
    end

    file = params[:dlens_file]

    validation = validate_upload(file, allowed_extensions: [ ".dlens" ])
    unless validation[:valid]
      redirect_to card_sets_path, alert: validation[:error]
      return
    end

    result = DelverImportService.new(file).import

    if result.success?
      message = "Imported #{result.imported} cards (#{result.foils_imported} foils)"
      message += ", skipped #{result.skipped} (not found in database)" if result.skipped > 0
      redirect_to card_sets_path, notice: message
    else
      error_msg = "Import failed: #{result.errors.first(3).join(', ')}"
      error_msg += "..." if result.errors.count > 3
      redirect_to card_sets_path, alert: error_msg
    end
  end
end
