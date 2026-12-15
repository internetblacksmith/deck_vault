# frozen_string_literal: true

module ApplicationHelper
  # A link in the navigation bar, marked as the current page while one of the
  # given controllers is serving the request. Controllers are named by path,
  # and a name also covers the controllers under it ("card_sets" covers
  # "card_sets/refreshes").
  def nav_link(name, path, *controllers)
    current = controllers.any? { |controller| controller_path == controller || controller_path.start_with?("#{controller}/") }

    link_to name, path, class: "app-nav-link", aria: { current: ("page" if current) }
  end
end
