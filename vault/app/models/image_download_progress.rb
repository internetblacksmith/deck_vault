# frozen_string_literal: true

require "sidekiq/api"

# How far the download of a set's card images has got
class ImageDownloadProgress
  # total is the number of cards to count against, when the caller already
  # has it; otherwise the set's cards are counted
  def initialize(card_set, total: nil)
    @card_set = card_set
    @total = total
  end

  def total = @total ||= @card_set.cards.count
  def downloaded = @downloaded ||= @card_set.cards.where.not(image_path: nil).count
  def missing = @missing ||= @card_set.cards.where(image_path: nil).count

  def percent
    total.positive? ? (downloaded.to_f / total * 100).round(1) : 0
  end

  # True while the set is marked as downloading and jobs are still queued
  def downloading?
    @card_set.downloading? && jobs_queued?
  end

  private

  # Without Redis nothing can be queued
  def jobs_queued?
    Sidekiq::Queue.new.size.positive?
  rescue RedisClient::Error
    false
  end
end
