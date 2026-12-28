require "base64"

class OfflineController < ApplicationController
  PACK_SIZE = 200

  def self.version(source, category)
    template = Rails.root.join("app/views/offline/show.html.erb")
    "#{source.dataset_sha256}-#{category}-#{Digest::SHA256.file(template).hexdigest}"
  end

  def show
    return head :service_unavailable unless current_source

    @category = selected_category
    questions = current_source.questions.for_category(@category).where(needs_review: false)
      .reorder(Arel.sql("RANDOM()")).limit(PACK_SIZE).preload(:answer_options, :question_images)
    dataset = Pdr::Dataset.new
    @pack = questions.filter_map do |question|
      options = question.answer_options
      correct = options.index(&:correct?)
      next unless correct && options.size >= 2

      images = question.question_images.map do |image|
        path = dataset.image_path(image.source_path)
        type = path.extname == ".png" ? "png" : "jpeg"
        "data:image/#{type};base64,#{Base64.strict_encode64(path.binread)}"
      end
      { text: question.body, options: options.map(&:body), correct: correct, images: images }
    end
    return head :service_unavailable if @pack.size < Exam::QUESTION_COUNT

    response.set_header("X-PDR-Pack", self.class.version(current_source, @category))
    response.set_header("Cache-Control", "private, no-store")
    render layout: false
  end
end
