# frozen_string_literal: true

require "rails_helper"

RSpec.describe ChatService do
  # The Anthropic API is stubbed at the HTTP level, so requests and responses
  # go through the real SDK client.
  let(:api_url) { "https://api.anthropic.com/v1/messages" }
  let(:service) { described_class.new }
  let(:sent_bodies) { [] }

  def api_message(content, stop_reason: "end_turn")
    {
      id: "msg_test",
      type: "message",
      role: "assistant",
      model: "claude-sonnet-4-20250514",
      content: content,
      stop_reason: stop_reason,
      stop_sequence: nil,
      usage: { input_tokens: 10, output_tokens: 5 }
    }
  end

  def stub_api(*messages)
    queue = messages.dup
    stub_request(:post, api_url).to_return do |request|
      sent_bodies << JSON.parse(request.body)
      message = queue.length > 1 ? queue.shift : queue.first
      { status: 200, headers: { "Content-Type" => "application/json" }, body: message.to_json }
    end
  end

  before do
    allow(Setting).to receive(:anthropic_api_key).and_return("test-key")
  end

  describe "#initialize" do
    it "does not need an API key" do
      allow(Setting).to receive(:anthropic_api_key).and_return(nil)

      expect { described_class.new }.not_to raise_error
    end
  end

  describe "#chat" do
    context "without an API key" do
      it "raises an error and makes no request" do
        allow(Setting).to receive(:anthropic_api_key).and_return(nil)
        stub_api(api_message([ { type: "text", text: "unused" } ]))

        expect { service.chat([ { role: "user", content: "Hello" } ]) }
          .to raise_error("Anthropic API key not configured. Please add it in Settings.")
        expect(a_request(:post, api_url)).not_to have_been_made
      end
    end

    context "with simple text response" do
      before do
        stub_api(api_message([ { type: "text", text: "Hello! I can help you with your collection." } ]))
      end

      it "returns the response text" do
        result = service.chat([ { role: "user", content: "Hello" } ])

        expect(result[:response]).to eq("Hello! I can help you with your collection.")
      end

      it "includes updated message history" do
        result = service.chat([ { role: "user", content: "Hello" } ])

        expect(result[:messages]).to be_an(Array)
        expect(result[:messages].last[:role]).to eq("assistant")
      end

      it "returns history that serialises to plain content blocks" do
        result = service.chat([ { role: "user", content: "Hello" } ])

        expect(result[:messages].as_json.last["content"]).to eq(
          [ { "type" => "text", "text" => "Hello! I can help you with your collection." } ]
        )
      end

      it "sends the model, token limit, system prompt and tools" do
        service.chat([ { role: "user", content: "Test message" } ])

        body = sent_bodies.first
        expect(body).to include(
          "model" => "claude-sonnet-4-20250514",
          "max_tokens" => ChatService::MAX_TOKENS,
          "system" => ChatService::SYSTEM_PROMPT
        )
        expect(body["tools"].map { |tool| tool["name"] }).to eq(ChatService::TOOLS.map { |tool| tool[:name] })
        expect(body["messages"]).to eq([ { "role" => "user", "content" => "Test message" } ])
      end

      it "authenticates with the configured API key" do
        service.chat([ { role: "user", content: "Hello" } ])

        expect(a_request(:post, api_url).with(headers: { "Authorization" => "Bearer test-key" })).to have_been_made
      end
    end

    context "with thinking and several text blocks" do
      it "joins the text blocks and ignores thinking" do
        stub_api(api_message([
          { type: "thinking", thinking: "", signature: "sig" },
          { type: "text", text: "First part." },
          { type: "text", text: "Second part." }
        ]))

        result = service.chat([ { role: "user", content: "Hello" } ])

        expect(result[:response]).to eq("First part.\n\nSecond part.")
      end
    end

    context "with no text in the response" do
      it "returns a fallback message" do
        stub_api(api_message([], stop_reason: "max_tokens"))

        result = service.chat([ { role: "user", content: "Hello" } ])

        expect(result[:response]).to eq("I couldn't generate a response.")
      end
    end

    context "when the model refuses" do
      it "returns a refusal message" do
        stub_api(api_message([], stop_reason: "refusal"))

        result = service.chat([ { role: "user", content: "Hello" } ])

        expect(result[:response]).to eq("I can't help with that request.")
      end
    end

    context "with tool use response" do
      let!(:card_set) { create(:card_set, :completed, code: "tst") }
      let!(:card) { create(:card, card_set: card_set, name: "Lightning Bolt") }

      let(:tool_use_message) do
        api_message(
          [
            { type: "thinking", thinking: "", signature: "sig" },
            { type: "tool_use", id: "toolu_123", name: "search_cards", input: { query: "bolt", set_code: "TST" } }
          ],
          stop_reason: "tool_use"
        )
      end
      let(:final_message) { api_message([ { type: "text", text: "You have Lightning Bolt." } ]) }

      before { stub_api(tool_use_message, final_message) }

      it "executes the tool and returns the final response" do
        result = service.chat([ { role: "user", content: "Do I have a bolt?" } ])

        expect(result[:response]).to eq("You have Lightning Bolt.")
      end

      it "makes a second API call with the tool result" do
        service.chat([ { role: "user", content: "Do I have a bolt?" } ])

        expect(sent_bodies.length).to eq(2)
        tool_result = sent_bodies.last["messages"].last["content"].first
        expect(tool_result).to include("type" => "tool_result", "tool_use_id" => "toolu_123")
        expect(JSON.parse(tool_result["content"]).first).to include("name" => "Lightning Bolt", "set_code" => "tst")
      end

      it "sends the assistant turn back unchanged, including thinking" do
        service.chat([ { role: "user", content: "Do I have a bolt?" } ])

        assistant_turn = sent_bodies.last["messages"][1]
        expect(assistant_turn["role"]).to eq("assistant")
        expect(assistant_turn["content"].map { |block| block["type"] }).to eq(%w[thinking tool_use])
        expect(assistant_turn["content"].first["signature"]).to eq("sig")
      end
    end

    context "when the model keeps calling tools" do
      it "stops after the maximum number of rounds" do
        stub_api(api_message(
          [ { type: "tool_use", id: "toolu_loop", name: "get_collection_stats", input: {} } ],
          stop_reason: "tool_use"
        ))

        expect { service.chat([ { role: "user", content: "Loop" } ]) }
          .to raise_error(/too many tool calls/)
        expect(sent_bodies.length).to eq(ChatService::MAX_TOOL_ROUNDS + 1)
      end
    end

    context "when the API returns an error" do
      it "raises the SDK's typed error" do
        stub_request(:post, api_url).to_return(
          status: 401,
          headers: { "Content-Type" => "application/json" },
          body: { type: "error", error: { type: "authentication_error", message: "invalid x-api-key" } }.to_json
        )

        expect { service.chat([ { role: "user", content: "Hello" } ]) }
          .to raise_error(Anthropic::Errors::AuthenticationError)
      end
    end
  end

  describe "tool execution" do
    let!(:card_set) { create(:card_set, :completed, name: "Test Set", code: "tst") }
    let!(:card1) { create(:card, card_set: card_set, name: "Lightning Bolt") }
    let!(:card2) { create(:card, card_set: card_set, name: "Counterspell") }
    let!(:collection) { create(:collection_card, card: card1, quantity: 4, foil_quantity: 1) }

    describe "#get_collection_stats" do
      it "returns collection statistics" do
        stats = service.send(:get_collection_stats)

        expect(stats[:sets_downloaded]).to eq(1)
        expect(stats[:total_cards_in_sets]).to eq(2)
        expect(stats[:unique_cards_owned]).to eq(1)
        expect(stats[:total_cards_owned]).to eq(5) # 4 regular + 1 foil
      end
    end

    describe "#list_sets" do
      it "returns completed sets" do
        sets = service.send(:list_sets)

        expect(sets.length).to eq(1)
        expect(sets.first[:code]).to eq("tst")
        expect(sets.first[:name]).to eq("Test Set")
        expect(sets.first[:cards_in_set]).to eq(2)
        expect(sets.first[:cards_owned]).to eq(1)
      end
    end

    describe "#get_set_cards" do
      it "returns cards for a set" do
        cards = service.send(:get_set_cards, "tst")

        expect(cards.length).to eq(2)
        bolt = cards.find { |c| c[:name] == "Lightning Bolt" }
        expect(bolt[:quantity]).to eq(4)
        expect(bolt[:foil_quantity]).to eq(1)
      end

      it "returns error for unknown set" do
        result = service.send(:get_set_cards, "unknown")

        expect(result[:error]).to include("not found")
      end
    end

    describe "#search_cards" do
      it "finds cards by name" do
        cards = service.send(:search_cards, "bolt")

        expect(cards.length).to eq(1)
        expect(cards.first[:name]).to eq("Lightning Bolt")
      end

      it "filters by set" do
        other_set = create(:card_set, :completed, code: "oth")
        create(:card, card_set: other_set, name: "Bolt of Lightning")

        cards = service.send(:search_cards, "bolt", "tst")

        expect(cards.length).to eq(1)
        expect(cards.first[:set_code]).to eq("tst")
      end
    end

    describe "#get_owned_cards" do
      it "returns only owned cards" do
        cards = service.send(:get_owned_cards, nil)

        expect(cards.length).to eq(1)
        expect(cards.first[:name]).to eq("Lightning Bolt")
      end
    end

    describe "#get_missing_cards" do
      it "returns only missing cards" do
        cards = service.send(:get_missing_cards, nil)

        expect(cards.length).to eq(1)
        expect(cards.first[:name]).to eq("Counterspell")
      end
    end

    describe "#update_card_quantity" do
      it "updates card quantity" do
        result = service.send(:update_card_quantity, card2.id, 3, nil)

        expect(result[:success]).to be true
        expect(result[:quantity]).to eq(3)
        expect(CollectionCard.find_by(card: card2).quantity).to eq(3)
      end

      it "updates foil quantity" do
        result = service.send(:update_card_quantity, card1.id, nil, 5)

        expect(result[:success]).to be true
        expect(result[:foil_quantity]).to eq(5)
        expect(CollectionCard.find_by(card: card1).foil_quantity).to eq(5)
      end

      it "returns error for unknown card" do
        result = service.send(:update_card_quantity, "nonexistent", 1, nil)

        expect(result[:error]).to include("not found")
      end
    end
  end

  describe "TOOLS constant" do
    it "defines all required tools" do
      tool_names = ChatService::TOOLS.map { |t| t[:name] }

      expect(tool_names).to include(
        "get_collection_stats",
        "list_sets",
        "get_set_cards",
        "search_cards",
        "get_owned_cards",
        "get_missing_cards",
        "update_card_quantity"
      )
    end

    it "includes input schemas for all tools" do
      ChatService::TOOLS.each do |tool|
        expect(tool[:input_schema]).to be_a(Hash)
        expect(tool[:input_schema][:type]).to eq("object")
      end
    end
  end
end
