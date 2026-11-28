class ApplicationController < ActionController::Base
  include Authentication
  helper_method :current_source, :current_user, :selected_category

  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  private

  def selected_category
    code = params[:category]
    return code if Pdr::Dataset::CATEGORIES.include?(code)

    current_user&.study_category || "B"
  end

  def current_user
    Current.user
  end

  def current_source
    @current_source ||= QuestionSource.where.not(imported_at: nil).order(imported_at: :desc).first
  end
end
