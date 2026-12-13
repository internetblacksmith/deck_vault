# frozen_string_literal: true

# The collection as a JSON backup file: show downloads it, create restores it
class Collection::BackupsController < Collection::BaseController
  def show
    send_json_download CollectionExport.backup, "mtg_collection"
  end

  def create
    files = params[:backup_files]
    files ||= params[:backup_file] ? [ params[:backup_file] ] : []

    if files.empty?
      redirect_to card_sets_path, alert: "Please select at least one backup file to import"
      return
    end

    validation = validate_uploads(files, allowed_extensions: [ ".json" ])
    unless validation[:valid]
      redirect_to card_sets_path, alert: validation[:errors].first
      return
    end

    total_imported = 0
    total_skipped = 0
    all_errors = []

    files.each do |file|
      result = import_json_file(file)
      total_imported += result[:imported]
      total_skipped += result[:skipped]
      all_errors.concat(result[:errors])
    end

    render_restore_result(total_imported, total_skipped, all_errors)
  end

  private

  def import_json_file(file)
    result = { imported: 0, skipped: 0, errors: [] }

    begin
      backup_data = JSON.parse(file.read)
      collection = backup_data["collection"]

      unless collection.is_a?(Array)
        result[:errors] << "#{file.original_filename}: Invalid backup file format"
        return result
      end

      collection.each do |item|
        card_id = item["card_id"]
        quantity = item["quantity"].to_i
        foil_quantity = item["foil_quantity"].to_i

        # Must preload card_set to avoid strict loading violation when touch: true triggers
        card = Card.includes(:card_set).find_by(id: card_id)
        unless card
          result[:skipped] += 1
          next
        end

        collection_card = CollectionCard.find_or_initialize_by(card_id: card_id)
        collection_card.card = card
        collection_card.quantity = quantity
        collection_card.foil_quantity = foil_quantity

        if collection_card.save
          result[:imported] += 1
        else
          result[:skipped] += 1
        end
      end
    rescue JSON::ParserError
      result[:errors] << "#{file.original_filename}: Invalid JSON file"
    rescue StandardError => e
      Rails.logger.error("Collection import error: #{e.message}")
      result[:errors] << "#{file.original_filename}: #{e.message}"
    end

    result
  end

  def render_restore_result(total_imported, total_skipped, all_errors)
    if total_imported > 0
      message = "Restored #{total_imported} cards"
      message += ", skipped #{total_skipped} (cards not in database)" if total_skipped > 0
      redirect_to card_sets_path, notice: message
    elsif all_errors.any?
      error_msg = "Import failed: #{all_errors.first(3).join('; ')}"
      error_msg += "..." if all_errors.count > 3
      redirect_to card_sets_path, alert: error_msg
    else
      redirect_to card_sets_path, alert: "No valid backup files provided"
    end
  end
end
