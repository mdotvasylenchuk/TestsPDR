class ProfilesController < ApplicationController
  def edit
    @user = current_user
  end

  def update
    @user = current_user
    if @user.update(params.expect(user: [:study_category]))
      redirect_to root_path, notice: "Категорію навчання збережено.", status: :see_other
    else
      flash.now[:alert] = "Обери категорію водіння зі списку."
      render :edit, status: :unprocessable_entity
    end
  end
end
