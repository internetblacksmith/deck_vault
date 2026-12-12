class RegistrationsController < ApplicationController
  skip_before_action :authenticate_user, only: [ :new, :create ]
  before_action :require_open_sign_up, only: [ :new, :create ]

  def new
    @user = User.new
  end

  def create
    @user = User.new(user_params)

    if @user.save
      reset_session
      session[:user_id] = @user.id
      redirect_to root_path, notice: "Account created successfully"
    else
      render :new, status: :unprocessable_entity
    end
  end

  private

  def require_open_sign_up
    return if User.sign_up_open?

    redirect_to login_path, alert: "Sign up is closed. Ask the owner of this Deck Vault for an account."
  end

  def user_params
    params.require(:user).permit(:username, :password, :password_confirmation)
  end
end
