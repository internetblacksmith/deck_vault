# frozen_string_literal: true

# The collection as a JSON backup file
class Collection::BackupsController < Collection::BaseController
  def show
    send_json_download CollectionExport.backup, "mtg_collection"
  end
end
