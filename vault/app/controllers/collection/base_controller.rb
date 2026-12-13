# frozen_string_literal: true

# Parent of the controllers that export or import the whole collection
class Collection::BaseController < ApplicationController
  include FileUploadable

  private

  def send_json_download(data, name)
    send_data data.to_json, filename: "#{name}_#{Date.current}.json", type: "application/json", disposition: "attachment"
  end
end
