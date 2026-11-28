class StatisticsController < ApplicationController
  def show
    @categories = DrivingCategory.order(:id)
    @category = params[:category].presence
    @query = params[:q].to_s.strip.first(200)
    @sort = QuestionStatistics::SORTS.key?(params[:sort]) ? params[:sort] : "recent"
    @page = [params[:page].to_i, 1].max
    statistics = QuestionStatistics.new(user: current_user, category: @category, query: @query,
      mistakes_only: params[:mistakes] == "1", sort: @sort, page: @page)
    @summary = statistics.summary
    @pages = [(@summary[:questions] / QuestionStatistics::PER_PAGE.to_f).ceil, 1].max
    if @page > @pages
      redirect_to statistics_path(request.query_parameters.merge(page: @pages))
      return
    end
    @questions = statistics.questions
  end

  def question
    @question = QuestionStatistics.new(user: current_user).find_question(params[:id])
    categories = @question.section.driving_categories
    @practice_category = categories.find_by(code: params[:category]) || categories.find_by(code: "B") || categories.first
  end
end
