# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V1 authentication" do
  let(:token_env_var) { Api::V1::BaseController::TOKEN_ENV_VAR }

  def configure_token(value)
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with(token_env_var).and_return(value)
  end

  context "with a token configured" do
    before { configure_token("secret-token") }

    it "accepts a request with the right bearer token" do
      get "/api/v1/stats", headers: { "Authorization" => "Bearer secret-token" }

      expect(response).to have_http_status(:ok)
    end

    it "rejects a request without a token" do
      get "/api/v1/stats"

      expect(response).to have_http_status(:unauthorized)
      expect(response.parsed_body["error"]).to eq("Missing or invalid API token")
      expect(response.headers["WWW-Authenticate"]).to include("Bearer")
    end

    it "rejects a request with the wrong token" do
      get "/api/v1/stats", headers: { "Authorization" => "Bearer wrong-token" }

      expect(response).to have_http_status(:unauthorized)
    end

    it "does not accept the token as a query parameter" do
      get "/api/v1/stats", params: { token: "secret-token" }

      expect(response).to have_http_status(:unauthorized)
    end

    it "protects write endpoints" do
      card = create(:card)

      patch "/api/v1/cards/#{card.id}", params: { quantity: 3 }

      expect(response).to have_http_status(:unauthorized)
      expect(CollectionCard.count).to eq(0)
    end

    it "protects the set download endpoint" do
      allow(ScryfallService).to receive(:download_set)

      post "/api/v1/sets/download", params: { set_code: "tla" }

      expect(response).to have_http_status(:unauthorized)
      expect(ScryfallService).not_to have_received(:download_set)
    end
  end

  context "with no token configured" do
    [ nil, "" ].each do |value|
      it "rejects every request when the variable is #{value.inspect}" do
        configure_token(value)

        get "/api/v1/stats", headers: { "Authorization" => "Bearer #{value}" }

        expect(response).to have_http_status(:unauthorized)
        expect(response.parsed_body["error"]).to include("API access is disabled")
      end
    end
  end
end
