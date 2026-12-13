# frozen_string_literal: true

class SessionsController < ApplicationController
  skip_before_action :authenticate_user, only: [ :new, :create ]

  def new
    # Show login form
  end

  def create
    throttle = LoginThrottle.new(request.remote_ip)
    return redirect_to(login_path, alert: too_many_attempts_message) if throttle.locked?

    user = User.find_by(username: params[:username])

    if user&.authenticate(params[:password])
      throttle.reset
      start_session_for(user)
      redirect_to root_path, notice: "Logged in successfully"
    else
      throttle.record_failure
      redirect_to login_path, alert: "Invalid username or password"
    end
  end

  def destroy
    log_out_everywhere(current_user) if current_user
    reset_session
    redirect_to login_path, notice: "Logged out successfully"
  end

  private

  # Ends every session of the user: cookies stop working because the token
  # changes, and websockets that are already open are closed.
  def log_out_everywhere(user)
    user.regenerate_session_token
    ActionCable.server.remote_connections.where(current_user: user).disconnect(reconnect: false)
  end

  def too_many_attempts_message
    "Too many login attempts. Please try again in #{LoginThrottle::LOCKOUT.in_minutes.to_i} minutes."
  end
end
