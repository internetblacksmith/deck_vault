# frozen_string_literal: true

class ChatController < ApplicationController
  HISTORY_ROLES = %w[user assistant].freeze

  def index
    # Chat page
  end

  def create
    history = text_history(params[:history])
    conversation = history + [ { role: "user", content: params[:message].to_s } ]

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

  # The browser keeps the conversation and sends it back with each message.
  # Only plain user and assistant text is accepted: tool calls, tool results
  # and thinking belong to a single reply and are never replayed, so one turn
  # can never leave a tool result without its tool call in the next request.
  def text_history(raw)
    entries = raw.is_a?(String) ? parse_history(raw) : raw
    return [] unless entries.is_a?(Array)

    entries.filter_map do |entry|
      next unless entry.respond_to?(:to_unsafe_h) || entry.is_a?(Hash)

      entry = (entry.respond_to?(:to_unsafe_h) ? entry.to_unsafe_h : entry).with_indifferent_access
      role = entry[:role]
      content = entry[:content]
      { role: role, content: content } if HISTORY_ROLES.include?(role) && content.is_a?(String) && content.present?
    end
  end

  def parse_history(json)
    return [] if json.blank?

    JSON.parse(json)
  rescue JSON::ParserError
    []
  end
end
