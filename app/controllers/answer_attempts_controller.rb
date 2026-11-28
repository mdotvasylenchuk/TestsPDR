class AnswerAttemptsController < ApplicationController
  def create
    category = selected_category
    question = current_source&.questions&.for_category(category)&.find(params[:question_id])
    raise ActiveRecord::RecordNotFound unless question
    option = question.answer_options.find_by(id: params[:answer_option_id])
    unless option
      redirect_to question_path(question, category: category), alert: "Обери один із варіантів відповіді.", status: :see_other
      return
    end
    attempt = option.answer_attempts.create!(user: current_user)
    redirect_to question_path(question, category: category, attempt_id: attempt.id), status: :see_other
  end
end
