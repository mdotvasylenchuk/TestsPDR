class SectionsController < ApplicationController
  def index
    @category = DrivingCategory.find_by(code: selected_category)
    @categories = DrivingCategory.order(:id)
    @sections = current_source && @category ? current_source.sections.joins(:category_sections).where(category_sections: { driving_category_id: @category.id }).ordered : Section.none
    @counts = Question.where(section_id: @sections.select(:id)).group(:section_id).count
    @review_count = Question.where(section_id: @sections.select(:id), needs_review: true).count
    if current_source && @category
      active = current_user.exams.in_progress.where(question_source: current_source, driving_category: @category).order(started_at: :desc)
      @active_exam = active.exam.first
      @active_learning = active.learning.first
    end
  end
end
