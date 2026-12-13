# frozen_string_literal: true

# Publishes the showcase data to a GitHub Gist, creating the Gist on first use
class GistExportService
  GITHUB_API_URL = "https://api.github.com"
  GIST_FILENAME = "deck_vault_collection.json"
  REQUEST_TIMEOUT = 30 # seconds

  class Error < StandardError; end
  class ConfigurationError < Error; end
  class ApiError < Error; end

  def initialize
    @github_token = Setting.github_token
    @gist_id = Setting.showcase_gist_id
  end

  # Export collection to GitHub Gist
  # Returns { success: true, gist_url: "...", raw_url: "..." } or { success: false, error: "..." }
  def export
    validate_configuration!

    collection_data = CollectionExport.showcase

    if @gist_id.present?
      update_gist(collection_data)
    else
      create_gist(collection_data)
    end
  rescue ConfigurationError => e
    { success: false, error: e.message }
  rescue ApiError => e
    { success: false, error: "GitHub API error: #{e.message}" }
  rescue *NetworkErrors::ALL => e
    Rails.logger.error("GistExportService error: #{e.message}")
    { success: false, error: "Could not reach GitHub: #{e.message}" }
  end

  # Get the raw URL for the Gist (for Showcase to fetch)
  def raw_url
    return nil unless @gist_id.present?

    "https://gist.githubusercontent.com/raw/#{@gist_id}/#{GIST_FILENAME}"
  end

  private

  def validate_configuration!
    raise ConfigurationError, "GITHUB_TOKEN not configured" if @github_token.blank?
  end

  def create_gist(data)
    response = github_request(
      method: :post,
      path: "/gists",
      body: {
        description: "Deck Vault Export - #{Time.current.strftime('%Y-%m-%d %H:%M')}",
        public: false,
        files: {
          GIST_FILENAME => {
            content: JSON.pretty_generate(data)
          }
        }
      }
    )

    gist_id = response["id"]
    raw_url = response.dig("files", GIST_FILENAME, "raw_url")

    # Auto-save the gist ID for future updates
    Setting.showcase_gist_id = gist_id

    Rails.logger.info("Created new Gist: #{gist_id}")

    {
      success: true,
      gist_id: gist_id,
      gist_url: response["html_url"],
      raw_url: raw_url,
      message: "Collection published successfully! Gist ID saved automatically."
    }
  end

  def update_gist(data)
    response = github_request(
      method: :patch,
      path: "/gists/#{@gist_id}",
      body: {
        description: "Deck Vault Export - #{Time.current.strftime('%Y-%m-%d %H:%M')}",
        files: {
          GIST_FILENAME => {
            content: JSON.pretty_generate(data)
          }
        }
      }
    )

    raw_url = response.dig("files", GIST_FILENAME, "raw_url")

    Rails.logger.info("Updated Gist: #{@gist_id}")

    {
      success: true,
      gist_id: @gist_id,
      gist_url: response["html_url"],
      raw_url: raw_url,
      message: "Collection published successfully!"
    }
  end

  # method is :post or :patch
  def github_request(method:, path:, body:)
    response = HTTParty.public_send(
      method,
      "#{GITHUB_API_URL}#{path}",
      headers: {
        "Authorization" => "Bearer #{@github_token}",
        "Accept" => "application/vnd.github+json",
        "User-Agent" => "DeckVault/1.0",
        "X-GitHub-Api-Version" => "2022-11-28",
        "Content-Type" => "application/json"
      },
      body: body.to_json,
      timeout: REQUEST_TIMEOUT
    )
    raise ApiError, "#{response.code}: #{error_message(response.body)}" unless response.success?

    JSON.parse(response.body)
  end

  # GitHub explains a failure as JSON with a message; anything else is shown as it came
  def error_message(body)
    JSON.parse(body)["message"]
  rescue JSON::ParserError, TypeError
    body
  end
end
