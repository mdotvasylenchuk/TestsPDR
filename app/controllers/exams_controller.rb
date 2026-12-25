class ExamsController < ApplicationController
  def create
    category = DrivingCategory.find_by!(code: params.fetch(:category) { selected_category })
    mode = params[:mode].presence || "exam"
    raise ActionController::BadRequest unless Exam.modes.key?(mode)
    exam = Exam.start!(source: current_source, category: category, user: current_user, mode: mode,
      timed: params[:timed].nil? || ActiveModel::Type::Boolean.new.cast(params[:timed]))
    session[:fresh_exam_id] = exam.id if exam.exam?
    redirect_to exam_path(exam), status: :see_other
  rescue Exam::NotEnoughQuestions => error
    redirect_to sections_path(category: category.code), alert: error.message, status: :see_other
  end

  def show
    no_store
    @exam = current_user.exams.includes(:driving_category).find(params[:id])
    @fresh_exam = session[:fresh_exam_id] == @exam.id
    session.delete(:fresh_exam_id) if @fresh_exam
    @exam.expire_if_due!
    @exam.finish_if_failed!
    @items = @exam.exam_questions.includes(:answer_option, question: [:section, :answer_options, :question_images]).to_a
    @answered_count = @items.count(&:answered?)
    @correct_count = @items.count { |item| item.correct == true }
    @incorrect_count = @items.count { |item| item.answered? && item.correct == false }
    position = params[:position].to_i
    default_item = @exam.completed? ? @items.select(&:answered?).max_by { |item| [item.answered_at, item.id] } : @items.find { |item| !item.answered? }
    @item = @items.find { |item| item.position == position } || default_item || @items.first
    if @exam.mistakes?
      @mistake_points = @item.mistake_points || current_user.mistake_reviews.find_by(question_id: @item.question_id)&.points || 0
      @fixed_count = @items.count { |item| item.mistake_points == MistakeReview::REQUIRED_POINTS }
      @mistakes_count = current_user.mistake_reviews.pending.where(question_id: @exam.question_source.questions.for_category(@exam.driving_category.code).select(:id)).count
    end
    @next_url = exam_path(@exam, position: @exam.next_unanswered_position(after: @item.position)) unless @exam.completed?
  end

  def destroy
    exam = current_user.with_lock("FOR NO KEY UPDATE") do
      current_user.exams.exam.find(params[:id]).tap(&:abandon!)
    end
    redirect_to sections_path(category: exam.driving_category.code), status: :see_other
  end

  def abandon
    current_user.with_lock("FOR NO KEY UPDATE") do
      current_user.exams.exam.find_by(id: params[:id])&.abandon!
    end
    head :no_content
  end

  def expire
    exam = current_user.exams.find(params[:id])
    exam.expire_if_due!
    redirect_to exam_path(exam, position: params[:position]), status: :see_other
  end
end
