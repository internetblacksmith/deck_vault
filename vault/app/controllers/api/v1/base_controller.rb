# frozen_string_literal: true

module Api
  module V1
    # JSON API for scripts and other programs. Every request must send
    # "Authorization: Bearer <token>", where the token is the value of the
    # DECK_VAULT_API_TOKEN environment variable. With no token configured the
    # API rejects every request.
    class BaseController < ActionController::API
      include ActionController::HttpAuthentication::Token::ControllerMethods

      TOKEN_ENV_VAR = "DECK_VAULT_API_TOKEN"

      before_action :authenticate_api_token

      rescue_from ActiveRecord::RecordNotFound, with: :not_found

      private

      def authenticate_api_token
        expected = ENV[TOKEN_ENV_VAR].presence
        return unauthorized("API access is disabled: #{TOKEN_ENV_VAR} is not set on the server") unless expected

        authenticated = authenticate_with_http_token do |token, _options|
          ActiveSupport::SecurityUtils.secure_compare(token, expected)
        end
        unauthorized("Missing or invalid API token") unless authenticated
      end

      def unauthorized(message)
        response.headers["WWW-Authenticate"] = 'Bearer realm="Deck Vault API"'
        render json: { error: message }, status: :unauthorized
      end

      def not_found
        render json: { error: "Not found" }, status: :not_found
      end
    end
  end
end
