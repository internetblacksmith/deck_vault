# frozen_string_literal: true

# Imports one or more Delver Lens CSV exports into the collection
class Collection::DelverCsvImportsController < Collection::BaseController
  def create
    files = params[:csv_files]
    files ||= params[:csv_file] ? [ params[:csv_file] ] : []

    if files.empty?
      redirect_to card_sets_path, alert: "Please select at least one CSV file to import"
      return
    end

    validation = validate_uploads(files, allowed_extensions: [ ".csv" ])
    unless validation[:valid]
      redirect_to card_sets_path, alert: validation[:errors].first
      return
    end

    mode = params[:import_mode]&.to_sym || :add
    render_result(mode, DelverCsvImportService.import_files(files.map(&:read), mode: mode))
  end

  private

  def render_result(mode, batch)
    if batch.anything_done?
      mode_text = mode == :replace ? "Replaced with" : "Added"
      message = "#{mode_text} #{batch.imported} cards"
      message += " (#{batch.foils_imported} foils)" if batch.foils_imported > 0
      message += ", skipped #{batch.skipped}" if batch.skipped > 0

      if mode == :add && batch.cards_affected > 0
        message += ". #{batch.cards_affected} cards marked NEW for binder placement"
      end

      if batch.downloaded_sets.any?
        set_names = batch.downloaded_sets.map { |s| s[:name] }.uniq
        message += ". Downloaded #{set_names.count} set(s): #{set_names.first(3).join(', ')}"
        message += "..." if set_names.count > 3
      end

      if batch.missing_sets.any?
        message += ". Could not find sets: #{batch.missing_sets.to_a.first(3).join(', ')}"
        message += "..." if batch.missing_sets.count > 3
      end

      if mode == :replace && batch.cards_affected > 0
        flash[:alert] = "Replace mode: Cards were NOT marked for binder placement"
      end

      redirect_to card_sets_path, notice: message
    elsif batch.errors.any?
      error_msg = "Import failed: #{batch.errors.first(3).join('; ')}"
      error_msg += "..." if batch.errors.count > 3
      redirect_to card_sets_path, alert: error_msg
    else
      redirect_to card_sets_path, alert: "No valid CSV files provided"
    end
  end
end
