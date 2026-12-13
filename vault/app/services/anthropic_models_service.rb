# frozen_string_literal: true

# Service to fetch available models from the Anthropic API
class AnthropicModelsService
  # The Settings page waits for this request, so give up quickly and without retries
  REQUEST_TIMEOUT = 10
  PAGE_SIZE = 100

  # Fallback models if API is unavailable or no API key configured
  FALLBACK_MODELS = [
    { id: "claude-opus-5-5", display_name: "Claude Opus 5.5" },
    { id: "claude-sonnet-5-5", display_name: "Claude Sonnet 5.5" },
    { id: "claude-haiku-5-5", display_name: "Claude Haiku 5.5" },
    { id: "claude-fable-5-2", display_name: "Claude Fable 5.2" }
  ].freeze

  def initialize(api_key: nil)
    @api_key = api_key || Setting.anthropic_api_key
  end

  # Fetch available models from Anthropic API
  # Returns array of hashes with :id and :display_name
  def fetch_models
    return fallback_models unless @api_key.present?

    client.models.list(limit: PAGE_SIZE).data
          .map { |model| { id: model.id, display_name: model.display_name.presence || model.id } }
          .sort_by { |model| model[:display_name] }
  # Broad on purpose: the SDK raises JSON::ParserError, NoMethodError or TypeError
  # for an answer of the wrong shape, and the settings page must still open
  rescue StandardError => e
    Rails.logger.error("Failed to fetch Anthropic models: #{e.message}")
    fallback_models
  end

  # Get models suitable for chat (filters out non-chat models)
  def chat_models
    models = fetch_models
    # Filter to only include Claude models that support messages API
    models.select { |m| m[:id].start_with?("claude-") && !m[:id].include?("instant") }
  end

  private

  def client
    Anthropic::Client.new(api_key: @api_key, timeout: REQUEST_TIMEOUT, max_retries: 0)
  end

  def fallback_models
    FALLBACK_MODELS.dup
  end
end
