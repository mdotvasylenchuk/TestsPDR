class ExamsController < ApplicationController
  def create
    category = DrivingCategory.find_by!(code: params[:category])
    mode = params[:mode].presence || "exam"
    raise ActionController::BadRequest unless Exam.modes.key?(mode)
    exam = Exam.start!(source: current_source, category: category, user: current_user, mode: mode,
      timed: params[:timed].nil? || ActiveModel::Type::Boolean.new.cast(params[:timed]))
    redirect_to exam_path(exam), status: :see_other
  rescue Exam::NotEnoughQuestions => error
    redirect_to sections_path(category: params[:category]), alert: error.message, status: :see_other
  end

  def show
    @exam = current_user.exams.includes(:driving_category).find(params[:id])
    @selected_category = session[:driving_category] = @exam.driving_category.code
    @exam.expire_if_due!
    @exam.finish_if_failed!
    @items = @exam.exam_questions.includes(:answer_option, question: [:section, :answer_options, :question_images]).to_a
    @answered_count = @items.count(&:answered?)
    @correct_count = @items.count { |item| item.correct == true }
    @incorrect_count = @items.count { |item| item.answered? && item.correct == false }
    position = params[:position].to_i
    default_item = @exam.completed? ? @items.select(&:answered?).max_by { |item| [item.answered_at, item.id] } : @items.find { |item| !item.answered? }
    @item = @items.find { |item| item.position == position } || default_item || @items.first
    @next_url = exam_path(@exam, position: @exam.next_unanswered_position(after: @item.position)) unless @exam.completed?
  end

  def expire
    exam = current_user.exams.find(params[:id])
    exam.expire_if_due!
    redirect_to exam_path(exam, position: params[:position]), status: :see_other
  end
end
