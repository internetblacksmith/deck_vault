# frozen_string_literal: true

# How complete the collection is for a group of cards: how many exist and
# how many are owned, overall and as regular and foil cards, and how many
# have their image downloaded. The cards need their collection card loaded.
class CollectionStats
  attr_reader :cards

  def initialize(cards)
    @cards = cards.to_a
  end

  # Stats for both groups of cards together
  def +(other)
    self.class.new(cards + other.cards)
  end

  def total = cards.size
  def owned = cards.count(&:owned?)
  def completion = percentage(owned, total)

  def normal_total = normal_cards.size
  def normal_owned = normal_cards.count(&:owned_regular?)
  def normal_completion = percentage(normal_owned, normal_total)

  def foil_total = foil_cards.size
  def foil_owned = foil_cards.count(&:owned_foil?)
  def foil_completion = percentage(foil_owned, foil_total)

  def images_downloaded = cards.count { |card| card.image_path.present? }
  def images_completion = percentage(images_downloaded, total)

  private

  def normal_cards = cards.select(&:nonfoil?)
  def foil_cards = cards.select(&:foil?)

  def percentage(part, whole)
    whole.positive? ? (part.to_f / whole * 100).round(1) : 0
  end
end
