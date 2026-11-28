class QuestionsController < ApplicationController
  before_action :set_category

  def index
    @sections = current_source ? current_source.sections.joins(:driving_categories).where(driving_categories: { code: @category }).ordered : Section.none
    scope = question_scope
    if params[:section_id].present?
      @section = @sections.find(params[:section_id])
      scope = scope.where(section: @section)
    end
    scope = scope.where(needs_review: true) if params[:review] == "1"
    @query = params[:q].to_s.strip.first(200)
    if @query.present?
      pattern = "%#{ActiveRecord::Base.sanitize_sql_like(@query)}%"
      scope = scope.where("questions.body ILIKE :pattern OR EXISTS (SELECT 1 FROM answer_options WHERE answer_options.question_id = questions.id AND answer_options.body ILIKE :pattern)", pattern: pattern)
    end
    @total = scope.count
    @pages = [(@total / 25.0).ceil, 1].max
    @page = params[:page].to_i.clamp(1, @pages)
    @questions = scope.joins(:section).order("sections.position", "questions.number").includes(:section).offset((@page - 1) * 25).limit(25)
  end

  def show
    @question = question_scope.includes(:section, :answer_options, :question_images).find(params[:id])
    @attempt = @question.answer_attempts.where(user: current_user).find(params[:attempt_id]) if params[:attempt_id].present?
    @next_question = question_scope.where(section_id: @question.section_id).where("number > ?", @question.number).ordered.first
  end

  private

  def set_category
    @category = selected_category
  end

  def question_scope
    return Question.none unless current_source
    current_source.questions.for_category(@category)
  end
end
