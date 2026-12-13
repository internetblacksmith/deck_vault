# frozen_string_literal: true

# Answers a missing record with a 404 in the format that was asked for
module NotFoundResponse
  extend ActiveSupport::Concern

  included do
    rescue_from ActiveRecord::RecordNotFound do
      respond_to do |format|
        format.json { render json: { success: false, error: "Record not found" }, status: :not_found }
        format.html { render file: Rails.root.join("public/404.html"), status: :not_found, layout: false }
      end
    end
  end
end
