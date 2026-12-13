# frozen_string_literal: true

module ApplicationCable
  # Only logged-in users may open a websocket. The session cookie is read the
  # same way web requests read it, so logging out also ends cable access.
  class Connection < ActionCable::Connection::Base
    identified_by :current_user

    def connect
      self.current_user = find_verified_user
    end

    private

    def find_verified_user
      session = cookies.encrypted[Rails.application.config.session_options[:key]]
      session = session.is_a?(Hash) ? session.with_indifferent_access : {}

      User.from_session(session[:user_id], session[:session_token]) || reject_unauthorized_connection
    end
  end
end
