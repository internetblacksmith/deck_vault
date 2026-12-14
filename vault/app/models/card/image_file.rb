# frozen_string_literal: true

# The picture of one face of a card, kept on disk under storage/card_images
class Card::ImageFile
  DIRECTORY = Rails.root.join("storage/card_images").freeze
  SUFFIXES = { front: "", back: "_back" }.freeze

  # Seconds to wait for the image
  DOWNLOAD_TIMEOUT = 30

  def self.download(card, face)
    new(card, face).download
  end

  def initialize(card, face)
    @filename = "#{card.id}#{SUFFIXES.fetch(face)}.jpg"
    @url = (face == :back ? card.back_face_image_uris : card.front_image_uris)["normal"]
  end

  # What a card stores to find the file: its place under storage/
  def path
    "card_images/#{filename}"
  end

  # Fetches the image unless it is already on disk. Returns the path, or nil
  # when the card has no address for this face or the download fails.
  def download
    return if url.blank?
    return path if File.exist?(file)

    response = HTTParty.get(url, timeout: DOWNLOAD_TIMEOUT)
    unless response.success?
      Rails.logger.warn("Failed to download image from #{url}")
      return
    end

    FileUtils.mkdir_p(DIRECTORY)
    File.binwrite(file, response.body)
    Rails.logger.info("Downloaded card image: #{filename}")
    path
  rescue *NetworkErrors::ALL => e
    Rails.logger.error("Error downloading card image #{filename}: #{e.message}")
    nil
  end

  private

  attr_reader :filename, :url

  def file
    DIRECTORY.join(filename)
  end
end
