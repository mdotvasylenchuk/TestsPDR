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
    def guidance = nil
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

  def test_feedback_link_prefills_only_the_current_public_question_and_opens_a_new_tab
    @question.body = "Що означає знак «&»? entry.other=підміна"
    [nil, Attempt.new(1, true)].each do |attempt|
      document = Nokogiri::HTML.fragment(render_question(attempt))
      link = document.at_css(".question-feedback a")
      refute_nil link
      uri = URI.parse(link["href"])
      assert_equal "docs.google.com", uri.host
      assert_equal "/forms/d/e/1FAIpQLSche-H2eVIZmAv25dDw8qXXTWWZAURl7rDk0Iu_08YkAr5CpQ/viewform", uri.path
      params = URI.decode_www_form(uri.query).to_h
      assert_equal %w[entry.1185835923 usp], params.keys.sort
      context = params.fetch("entry.1185835923")
      assert_includes context, "1-1"
      assert_includes context, @question.body
      assert_includes context, "/questions/1"
      assert_includes context, "category=B"
      assert_equal "_blank", link["target"]
      assert_equal "noopener noreferrer", link["rel"]
      assert_equal "false", link["data-turbo"]
      assert_includes document.at_css(".question-feedback").text, "Потрібен вхід у Google"
    end
  end

  def test_supplementary_guidance_is_hidden_before_answer_and_distinguishes_context_from_proof
    @question.define_singleton_method(:rule_references) { { "status" => "outside_pdr", "reason" => "Немає прямої норми." } }
    @question.define_singleton_method(:guidance) do
      { "coverage" => "context_only", "explanation" => "Навчальна довідка про безпечне гальмування.",
        "warning" => "Ключ тесту не враховує особливостей ABS.", "sources" => [
          { "title" => "Гальмівні системи", "publisher" => "Bosch", "language" => "en", "url" => "https://www.bosch-mobility.com/en/solutions/braking-systems/" }
        ] }
    end
    unanswered = render_question(nil)
    refute_includes unanswered, "bosch-mobility.com"
    refute_includes unanswered, "особливостей ABS"
    html = render_question(Attempt.new(1, true))
    assert_includes html, "Довідка до питання"
    assert_includes html, "не підтверджує точне формулювання"
    assert_includes html, "Ключ тесту не враховує особливостей ABS"
    assert_includes html, "англійською"
    link = Nokogiri::HTML.fragment(html).at_css(".question-guidance a")
    assert_equal "_blank", link["target"]
    assert_equal "noopener noreferrer", link["rel"]
  end

  def test_exam_references_are_hidden_until_answered_or_completed
    item_class = Struct.new(:question, :answer_option_id, :correct) do
      def answered? = answer_option_id.present?
    end
    exam_class = Struct.new(:completed) do
      def completed? = completed
      def exam? = true
      def mode = "exam"
      def driving_category = Struct.new(:code).new("B")
    end
    item = item_class.new(@question, nil, nil)
    exam = exam_class.new(false)
    render = -> { ApplicationController.render(partial: "exams/question", locals: { item: item, exam: exam, next_url: "/exams/1" }) }
    unanswered_html = render.call
    refute_includes unanswered_html, "green-way.com.ua"
    assert Nokogiri::HTML.fragment(unanswered_html).at_css(".question-feedback a")
    item.answer_option_id = 1
    item.correct = true
    assert_includes render.call, "ПДР 23.2 б)"
    assert Nokogiri::HTML.fragment(render.call).at_css(".question-feedback a")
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
