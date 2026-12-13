# frozen_string_literal: true

# The spare copies in the collection, for selling or trading
class Collection::DuplicatesController < Collection::BaseController
  def show
    send_json_download CollectionExport.duplicates, "mtg_duplicates"
  end
end
