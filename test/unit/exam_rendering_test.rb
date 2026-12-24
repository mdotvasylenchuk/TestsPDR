require_relative "question_rendering_test"

class ExamRenderingTest < Minitest::Test
  ViewExam = Struct.new(:id, :driving_category, :expires_at, :completed_at, :mode, :started_at) do
    include ActiveModel::Conversion
    include ExamTiming
    def self.model_name = ActiveModel::Name.new(self, nil, "Exam")
    def model_name = self.class.model_name
    def persisted? = true
    def completed? = completed_at.present?
    def learning? = mode == "learning"
    def exam? = mode == "exam"
  end
  Item = Struct.new(:id, :position, :question, :answer_option_id, :correct) do
    include ActiveModel::Conversion
    def self.model_name = ActiveModel::Name.new(self, nil, "ExamQuestion")
    def model_name = self.class.model_name
    def persisted? = true
    def answered? = answer_option_id.present?
  end

  def setup
    @exam = ViewExam.new(1, Struct.new(:code).new("B"), nil, nil, "exam", 3.minutes.ago)
    question = QuestionRenderingTest::ViewQuestion.new(1, QuestionRenderingTest::Section.new("1"), 1, 1, "Тестове питання?",
      [QuestionRenderingTest::Option.new(1, 1, "Так", true), QuestionRenderingTest::Option.new(2, 2, "Ні", false)], [])
    @items = (1..20).map { |number| Item.new(number, number, question, nil, nil) }
  end

  def test_answered_question_shows_feedback_and_colors_without_allowing_changes
    @items.first.answer_option_id = 2
    @items.first.correct = false
    @items[1].answer_option_id = 1
    @items[1].correct = true
    html = ApplicationController.render(template: "exams/show", assigns: {
      exam: @exam, items: @items, item: @items.first, answered_count: 2,
      feedback: true, next_url: "/exams/1?position=2"
    })
    assert_equal 20, Nokogiri::HTML(html).css(".quiz-navigation .exam-number").size
    assert_equal 0, html.scan('type="radio"').size
    assert_includes html, "answer-correct"
    assert_includes html, "answer-incorrect"
    assert_includes html, "exam-number-incorrect"
    assert_includes html, "exam-number-correct"
    refute_includes html, 'data-controller="exam-feedback"'
  end

  def test_unanswered_question_auto_submits_without_showing_the_solution
    html = ApplicationController.render(template: "exams/show", assigns: {
      exam: @exam, items: @items, item: @items.first, answered_count: 0,
      feedback: false, next_url: "/exams/1?position=2"
    })
    assert_equal 2, html.scan('type="radio"').size
    assert_includes html, 'data-answer-auto-submit-value="true"'
    assert_includes html, 'value="patch"'
    document = Nokogiri::HTML(html)
    assert document.at_css("body.quiz-page main.quiz-main .quiz-question")
    assert_nil document.at_css('nav[aria-label="Основна навігація"]')
    assert_nil document.at_css("footer")
    assert_nil document.at_css("progress")
    assert_nil document.at_css("details")
    assert_equal 20, document.css("header + .quiz-navigation .exam-number").size
    assert_nil document.at_css("details .quiz-navigation")
    assert_equal "no-cache", document.at_css('meta[name="turbo-cache-control"]')["content"]
    refute_includes html, "Без таймера"
    refute_includes html, "Обери відповідь — одразу відкриється"
    refute_includes html, "answer-correct"
    refute_includes html, "answer-incorrect"
    refute_includes html, 'data-controller="exam-feedback"'
  end

  def test_timed_exam_has_a_server_deadline_and_expiry_form
    @exam.expires_at = 20.minutes.from_now
    html = ApplicationController.render(template: "exams/show", assigns: {
      exam: @exam, items: @items, item: @items.first, answered_count: 0,
      feedback: false, next_url: "/exams/1?position=2"
    })
    assert_includes html, 'data-controller="exam-timer exam-exit"'
    assert_includes html, 'data-exam-timer-expires-at-value='
    assert_includes html, 'action="/exams/1/expire"'
    assert_includes html, 'role="timer"'
  end

  def test_explicitly_untimed_exam_has_neither_countdown_nor_elapsed_clock
    html = ApplicationController.render(template: "exams/show", assigns: {
      exam: @exam, items: @items, item: @items.first, answered_count: 0,
      next_url: "/exams/1?position=2"
    })
    document = Nokogiri::HTML(html)
    assert_nil document.at_css("[role=timer]")
    assert_nil document.at_css("[data-controller~=exam-timer]")
    assert_nil document.at_css('form[action="/exams/1/expire"]')
    refute_includes html, "Час від початку"
  end

  def test_third_mistake_keeps_the_current_question_and_allows_read_only_review
    @exam.completed_at = Time.current
    @items.first(3).each { |item| item.answer_option_id = 2; item.correct = false }
    html = ApplicationController.render(template: "exams/show", assigns: {
      exam: @exam, items: @items, item: @items[2], correct_count: 0,
      incorrect_count: 3, answered_count: 3, feedback: false, next_url: nil
    })
    assert_includes html, "Іспит завершено: третя помилка"
    assert_includes html, "Питання 3 з 20"
    assert_includes html, "Помилок: 3"
    assert_equal 20, Nokogiri::HTML(html).css(".quiz-navigation .exam-number").size
    assert_includes html, 'href="#exam-answers"'
    assert_equal 0, html.scan('type="radio"').size
    refute_includes html, 'data-controller="exam-feedback"'
    assert_nil Nokogiri::HTML(html).at_css('[data-controller~=exam-timer]')
    refute_includes html, "Перехід відбудеться автоматично"
  end

  def test_completed_exam_allows_inspecting_an_unanswered_question_without_submitting
    @exam.completed_at = Time.current
    html = ApplicationController.render(template: "exams/show", assigns: {
      exam: @exam, items: @items, item: @items[9], correct_count: 0,
      incorrect_count: 3, answered_count: 3, feedback: false, next_url: nil
    })
    assert_includes html, "Питання 10 з 20"
    assert_includes html, "На це питання відповіді не було"
    assert_includes html, "Правильна відповідь"
    assert_equal 0, html.scan('type="radio"').size
  end

  def test_timeout_stays_on_the_question_with_counts_of_unanswered_questions
    @exam.expires_at = 1.minute.ago
    @exam.completed_at = @exam.expires_at
    @items.first.answer_option_id = 2
    @items.first.correct = false
    html = ApplicationController.render(template: "exams/show", assigns: {
      exam: @exam, items: @items, item: @items.first, correct_count: 0,
      incorrect_count: 1, answered_count: 1, feedback: false, next_url: nil
    })
    assert_includes html, "Час вичерпано"
    assert_includes html, "Помилок: 1"
    assert_includes html, "Без відповіді: 19"
    refute_includes html, 'data-controller="exam-feedback"'
  end

  def test_learning_shows_wrong_answer_with_manual_navigation_and_no_timer
    @exam.mode = "learning"
    @items.first.answer_option_id = 2
    @items.first.correct = false
    html = ApplicationController.render(template: "exams/show", assigns: {
      exam: @exam, items: @items, item: @items.first, answered_count: 1,
      next_url: "/exams/1?position=2"
    })
    assert_includes html, "Навчання: категорія B"
    assert_includes html, "Наступне питання"
    assert_includes html, "answer-incorrect"
    assert_includes html, "answer-correct"
    assert_nil Nokogiri::HTML(html).at_css('[data-controller~=exam-timer]')
    refute_includes html, 'data-controller="exam-feedback"'
    refute_includes html, "Іспит завершується після третьої помилки"
  end

  def test_learning_completes_after_twenty_answers_even_with_twenty_mistakes
    @exam.mode = "learning"
    @exam.completed_at = Time.current
    @items.each { |item| item.answer_option_id = 2; item.correct = false }
    html = ApplicationController.render(template: "exams/show", assigns: {
      exam: @exam, items: @items, item: @items.last, answered_count: 20,
      correct_count: 0, incorrect_count: 20, next_url: nil
    })
    assert_includes html, "Навчання завершено"
    assert_includes html, "Помилок: 20"
    assert_includes html, "Нове навчання"
    refute_includes html, "Іспит завершено: третя помилка"
  end
end
