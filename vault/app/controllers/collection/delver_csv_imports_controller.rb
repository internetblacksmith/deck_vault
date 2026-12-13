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
    total_imported = 0
    total_foils_imported = 0
    total_skipped = 0
    all_errors = []
    all_downloaded_sets = []
    all_missing_sets = Set.new

    files.each do |file|
      unless file.original_filename.end_with?(".csv")
        all_errors << "#{file.original_filename}: Please upload CSV files only"
        next
      end

      begin
        csv_content = file.read.force_encoding("UTF-8")
        result = DelverCsvImportService.new(csv_content, mode: mode).import

        if result.success?
          total_imported += result.imported
          total_foils_imported += result.foils_imported
          total_skipped += result.skipped
          all_downloaded_sets.concat(result.downloaded_sets)
          all_missing_sets.merge(result.missing_sets)
        else
          all_errors.concat(result.errors)
        end
      rescue StandardError => e
        all_errors << "#{file.original_filename}: #{e.message}"
      end
    end

    render_result(mode, total_imported, total_foils_imported, total_skipped, all_errors, all_downloaded_sets, all_missing_sets)
  end

  private

  def render_result(mode, total_imported, total_foils_imported, total_skipped, all_errors, all_downloaded_sets, all_missing_sets)
    if total_imported > 0 || total_foils_imported > 0 || total_skipped > 0
      mode_text = mode == :replace ? "Replaced with" : "Added"
      message = "#{mode_text} #{total_imported} cards"
      message += " (#{total_foils_imported} foils)" if total_foils_imported > 0
      message += ", skipped #{total_skipped}" if total_skipped > 0

      total_cards_affected = total_imported + total_foils_imported
      if mode == :add && total_cards_affected > 0
        message += ". #{total_cards_affected} cards marked NEW for binder placement"
      end

      if all_downloaded_sets.any?
        set_names = all_downloaded_sets.map { |s| s[:name] }.uniq
        message += ". Downloaded #{set_names.count} set(s): #{set_names.first(3).join(', ')}"
        message += "..." if set_names.count > 3
      end

      if all_missing_sets.any?
        message += ". Could not find sets: #{all_missing_sets.to_a.first(3).join(', ')}"
        message += "..." if all_missing_sets.count > 3
      end

      if mode == :replace && total_cards_affected > 0
        flash[:alert] = "Replace mode: Cards were NOT marked for binder placement"
      end

      redirect_to card_sets_path, notice: message
    elsif all_errors.any?
      error_msg = "Import failed: #{all_errors.first(3).join('; ')}"
      error_msg += "..." if all_errors.count > 3
      redirect_to card_sets_path, alert: error_msg
    else
      redirect_to card_sets_path, alert: "No valid CSV files provided"
    end
  end
end
