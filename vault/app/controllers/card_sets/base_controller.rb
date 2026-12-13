# frozen_string_literal: true

# Parent of the controllers for resources that belong to one card set
class CardSets::BaseController < ApplicationController
  include NotFoundResponse

  before_action :set_card_set

  private

  def set_card_set
    @card_set = CardSet.find(params[:card_set_id])
  end
end
