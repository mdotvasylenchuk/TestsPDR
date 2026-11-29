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
    def rule_references
      { "status" => "mapped", "rationale" => "Вимоги до буксирування.", "rules" => [
        { "label" => "ПДР 23.2 б)", "url" => "https://green-way.com.ua/uk/dovidniki/pdr-slider/rozdil-23/punkt-2_b" }
      ] }
    end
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
    refute_includes html, "green-way.com.ua"
    refute_includes html, "Вимоги до буксирування"
  end

  def test_wrong_answer_renders_feedback_and_the_correct_choice
    html = render_question(Attempt.new(2, false))
    assert_includes html, "Цього разу помилка"
    assert_includes html, 'class="answer-option answer-correct"'
    assert_includes html, 'class="answer-option answer-incorrect"'
    refute_includes html, 'type="radio"'
    assert_includes html, "ПДР 23.2 б)"
    assert_includes html, 'rel="noopener noreferrer"'
  end

  def test_exam_references_are_hidden_until_answered_or_completed
    item_class = Struct.new(:question, :answer_option_id, :correct) do
      def answered? = answer_option_id.present?
    end
    exam_class = Struct.new(:completed) do
      def completed? = completed
    end
    item = item_class.new(@question, nil, nil)
    exam = exam_class.new(false)
    render = -> { ApplicationController.render(partial: "exams/question", locals: { item: item, exam: exam, next_url: "/exams/1" }) }
    refute_includes render.call, "green-way.com.ua"
    item.answer_option_id = 1
    item.correct = true
    assert_includes render.call, "ПДР 23.2 б)"
    item.answer_option_id = nil
    exam.completed = true
    assert_includes render.call, "ПДР 23.2 б)"
  end

  private

  def render_question(attempt)
    ApplicationController.render(partial: "questions/question", locals: {
      question: @question, attempt: attempt, next_question: nil, category: "B"
    })
  end
end
