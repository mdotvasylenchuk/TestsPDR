class RegistrationsController < ApplicationController
  allow_unauthenticated_access only: [:new, :create]

  def new
    return redirect_to root_path if authenticated?
    @user = User.new
    @first_profile = !User.exists?
  end

  def create
    return redirect_to root_path if authenticated?
    @user = User.new(params.expect(user: [:login, :password, :password_confirmation]))
    RegisterUser.call(@user)
    start_new_session_for(@user)
    redirect_to root_path, status: :see_other
  rescue ActiveRecord::RecordInvalid
    @first_profile = !User.exists?
    render :new, status: :unprocessable_entity
  rescue ActiveRecord::RecordNotUnique
    @user.errors.add(:login, :taken)
    @first_profile = !User.exists?
    render :new, status: :unprocessable_entity
  end
end
