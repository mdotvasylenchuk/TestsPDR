ENV["RAILS_ENV"] ||= "test"
require_relative "../../config/environment"
require "minitest/autorun"

# Exercise the actual Rails/Hotwire templates without opening a DB connection.
class QuestionRenderingTest < Minitest::Test
  Option = Struct.new(:id, :position, :body, :correct) do
    def correct? = correct
  end
  Section = Struct.new(:code)
  Attempt = Struct.new(:answer_option_id, :correct) do
    def correct? = correct
  end
  ViewQuestion = Struct.new(:id, :section, :section_id, :number, :body, :answer_options, :question_images) do
    include ActiveModel::Conversion
    def self.model_name = ActiveModel::Name.new(self, nil, "Question")
    def model_name = self.class.model_name
    def persisted? = true
    def needs_review? = false
    def source_key = "1-1"
    def source_page = 1
    def verification_status = "manual"
  end

  def setup
    @question = ViewQuestion.new(1, Section.new("1"), 1, 1, "Тестове питання?",
      [Option.new(1, 1, "Так", true), Option.new(2, 2, "Ні", false)], [])
  end

  def test_unanswered_question_renders_radio_buttons_without_the_solution
    html = render_question(nil)
    assert_includes html, 'turbo-frame id="question_1"'
    assert_equal 2, html.scan('type="radio"').size
    refute_includes html, 'class="answer-option answer-correct"'
  end

  def test_wrong_answer_renders_feedback_and_the_correct_choice
    html = render_question(Attempt.new(2, false))
    assert_includes html, "Цього разу помилка"
    assert_includes html, 'class="answer-option answer-correct"'
    assert_includes html, 'class="answer-option answer-incorrect"'
    refute_includes html, 'type="radio"'
  end

  private

  def render_question(attempt)
    ApplicationController.render(partial: "questions/question", locals: {
      question: @question, attempt: attempt, next_question: nil, category: "B"
    })
  end
end
