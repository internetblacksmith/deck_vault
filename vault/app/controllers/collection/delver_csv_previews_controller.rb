# frozen_string_literal: true

# Shows what a Delver Lens CSV import would do, as JSON, without changing anything
class Collection::DelverCsvPreviewsController < Collection::BaseController
  def create
    files = params[:csv_files]
    files ||= params[:csv_file] ? [ params[:csv_file] ] : []

    if files.empty?
      render json: { success: false, error: "Please select at least one CSV file" }, status: :unprocessable_content
      return
    end

    validation = validate_uploads(files, allowed_extensions: [ ".csv" ])
    unless validation[:valid]
      render json: { success: false, errors: validation[:errors] }, status: :unprocessable_content
      return
    end

    all_cards = []
    all_errors = []
    found_sets = {}
    missing_sets = Set.new

    files.each do |file|
      unless file.original_filename.end_with?(".csv")
        all_errors << "#{file.original_filename}: Please upload CSV files only"
        next
      end

      begin
        csv_content = file.read.force_encoding("UTF-8")
        result = DelverCsvPreviewService.new(csv_content).preview

        if result.success?
          all_cards.concat(result.cards)
          found_sets.merge!(result.found_sets)
          missing_sets.merge(result.missing_sets)
        else
          all_errors.concat(result.errors.map { |e| "#{file.original_filename}: #{e}" })
        end
      rescue StandardError => e
        all_errors << "#{file.original_filename}: #{e.message}"
      end
    end

    if all_cards.empty? && all_errors.any?
      render json: { success: false, errors: all_errors }, status: :unprocessable_content
      return
    end

    render_preview_json(all_cards, found_sets, missing_sets, all_errors)
  end

  private

  def render_preview_json(all_cards, found_sets, missing_sets, all_errors)
    cards_by_set = all_cards.group_by(&:set_code).transform_values do |cards|
      {
        set_name: cards.first.set_name,
        missing: missing_sets.include?(cards.first.set_code.downcase),
        cards: cards.first(50).map { |c| { name: c.name, quantity: c.quantity, foil: c.foil } },
        total_cards: cards.size,
        truncated: cards.size > 50
      }
    end

    render json: {
      success: true,
      total_count: all_cards.sum(&:quantity),
      regular_count: all_cards.reject(&:foil).sum(&:quantity),
      foil_count: all_cards.select(&:foil).sum(&:quantity),
      unique_count: all_cards.size,
      found_sets: found_sets.values.uniq,
      missing_sets: missing_sets.to_a.map(&:upcase),
      cards_by_set: cards_by_set,
      truncated: all_cards.size > 500,
      errors: all_errors
    }
  end
end
