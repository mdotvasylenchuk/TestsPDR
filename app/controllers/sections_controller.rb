class SectionsController < ApplicationController
  def index
    response.set_header("X-PDR-Ready", "1")
    @category = DrivingCategory.find_by(code: selected_category)
    @sections = current_source && @category ? current_source.sections.joins(:category_sections).where(category_sections: { driving_category_id: @category.id }).ordered : Section.none
    @counts = Question.where(section_id: @sections.select(:id)).group(:section_id).count
    @review_count = Question.where(section_id: @sections.select(:id), needs_review: true).count
    if current_source && @category
      @offline_version = OfflineController.version(current_source, @category.code)
      active = current_user.exams.in_progress.where(question_source: current_source, driving_category: @category).order(started_at: :desc)
      @active_learning = active.learning.first
      @active_mistakes = active.mistakes.first
      @mistakes_count = current_user.mistake_reviews.pending.where(question_id: current_source.questions.for_category(@category.code).select(:id)).count
    end
  end
end
