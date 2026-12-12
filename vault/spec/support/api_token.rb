# frozen_string_literal: true

# Configures an API token and sends it with every request made in the group,
# unless the example passes its own Authorization header.
RSpec.shared_context "with API token" do
  let(:api_token) { "test-api-token" }

  before do
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with(Api::V1::BaseController::TOKEN_ENV_VAR).and_return(api_token)
  end

  %i[get post patch put delete].each do |verb|
    define_method(verb) do |path, **args|
      headers = { "Authorization" => "Bearer #{api_token}" }.merge(args[:headers] || {})
      super(path, **args, headers: headers)
    end
  end
end
