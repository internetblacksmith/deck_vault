# frozen_string_literal: true

class ChatController < ApplicationController
  HISTORY_ROLES = %w[user assistant].freeze
  # Limits on what one request can make the app send to the API
  MAX_MESSAGE_LENGTH = 8_000
  MAX_HISTORY_ENTRIES = 40
  MAX_HISTORY_ENTRY_LENGTH = 64_000

  def index
    # Chat page
  end

  def create
    history = text_history(params[:history])
    message = params[:message].to_s
    return render_message_too_long(history) if message.length > MAX_MESSAGE_LENGTH

    conversation = history + [ { role: "user", content: message } ]

    begin
      result = ChatService.new.chat(conversation)

      render json: {
        response: result[:response],
        history: conversation + [ { role: "assistant", content: result[:response] } ]
      }
    rescue StandardError => e
      Rails.logger.error("Chat error: #{e.message}")
      # The failed message is left out so that a retry does not send it twice
      render json: {
        response: "Sorry, I encountered an error: #{e.message}",
        history: history
      }, status: :internal_server_error
    end
  end

  private

  def render_message_too_long(history)
    render json: {
      response: "That message is too long. The limit is #{MAX_MESSAGE_LENGTH} characters.",
      history: history
    }, status: :unprocessable_content
  end

  # The browser keeps the conversation and sends it back with each message.
  # Only plain user and assistant text is accepted: tool calls, tool results
  # and thinking belong to a single reply and are never replayed, so one turn
  # can never leave a tool result without its tool call in the next request.
  # Only the most recent entries are kept, starting at a user message.
  def text_history(raw)
    entries = raw.is_a?(String) ? parse_history(raw) : raw
    return [] unless entries.is_a?(Array)

    texts = entries.filter_map do |entry|
      next unless entry.respond_to?(:to_unsafe_h) || entry.is_a?(Hash)

      entry = (entry.respond_to?(:to_unsafe_h) ? entry.to_unsafe_h : entry).with_indifferent_access
      role = entry[:role]
      content = entry[:content]
      next unless HISTORY_ROLES.include?(role) && content.is_a?(String) && content.present?

      { role: role, content: content.first(MAX_HISTORY_ENTRY_LENGTH) }
    end

    texts.last(MAX_HISTORY_ENTRIES).drop_while { |entry| entry[:role] != "user" }
  end

  def parse_history(json)
    return [] if json.blank?

    JSON.parse(json)
  rescue JSON::ParserError
    []
  end
end
