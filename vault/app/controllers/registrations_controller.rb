# frozen_string_literal: true

class RegistrationsController < ApplicationController
  skip_before_action :authenticate_user, only: [ :new, :create ]
  before_action :require_open_sign_up, only: [ :new, :create ]
  before_action :require_sign_up_token, only: :create

  def new
    @user = User.new
  end

  def create
    @user = User.new(user_params)

    if @user.save
      start_session_for(@user)
      redirect_to root_path, notice: "Account created successfully"
    else
      render :new, status: :unprocessable_content
    end
  end

  private

  def require_open_sign_up
    return if User.sign_up_open?

    redirect_to login_path, alert: "Sign up is closed. Ask the owner of this Deck Vault for an account."
  end

  def require_sign_up_token
    expected = User.sign_up_token
    return unless expected
    return if ActiveSupport::SecurityUtils.secure_compare(params[:sign_up_token].to_s, expected)

    @user = User.new(username: user_params[:username])
    @user.errors.add(:base, "Sign-up token is not correct")
    render :new, status: :unprocessable_content
  end

  def user_params
    params.require(:user).permit(:username, :password, :password_confirmation)
  end
end
