# frozen_string_literal: true

# The collection in the format the showcase site reads
class Collection::ShowcasesController < Collection::BaseController
  # Download the showcase data as a file
  def show
    send_json_download CollectionExport.showcase, "mtg_showcase"
  end

  # Publish the showcase data to a GitHub Gist
  def create
    result = GistExportService.new.export

    respond_to do |format|
      if result[:success]
        format.json { render json: result }
        format.html { redirect_to card_sets_path, notice: result[:message] }
      else
        format.json { render json: result, status: :unprocessable_content }
        format.html { redirect_to card_sets_path, alert: result[:error] }
      end
    end
  end
end
