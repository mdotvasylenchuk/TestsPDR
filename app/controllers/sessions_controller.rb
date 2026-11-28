class SessionsController < ApplicationController
  allow_unauthenticated_access only: %i[ new create ]
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> { redirect_to new_session_path, alert: "Забагато спроб. Спробуй через кілька хвилин." }

  def new
    redirect_to root_path if authenticated?
  end

  def create
    credentials = params.permit(:login, :password)
    if credentials[:login].present? && credentials[:password].present? && (user = User.authenticate_by(credentials))
      destination = after_authentication_url
      start_new_session_for user
      redirect_to destination, status: :see_other
    else
      redirect_to new_session_path, alert: "Неправильний логін або пароль.", status: :see_other
    end
  end

  def destroy
    terminate_session
    redirect_to new_session_path, status: :see_other
  end
end
