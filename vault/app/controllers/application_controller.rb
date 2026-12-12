class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  before_action :authenticate_user

  helper_method :current_user

  private

  def authenticate_user
    unless current_user
      redirect_to login_path, alert: "Please log in first"
    end
  end

  def current_user
    return @current_user if defined?(@current_user)

    @current_user = user_from_session
  end

  def user_from_session
    user = User.find_by(id: session[:user_id]) if session[:user_id]
    token = session[:session_token]
    return unless user && token.is_a?(String)

    user if ActiveSupport::SecurityUtils.secure_compare(token, user.session_token)
  end

  def start_session_for(user)
    reset_session
    session[:user_id] = user.id
    session[:session_token] = user.session_token
  end
end
