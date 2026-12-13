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

    restore = CollectionRestore.new
    files.each { |file| restore.add(file.original_filename, file.read) }

    render_restore_result(restore.imported, restore.skipped, restore.errors)
  end

  private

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
