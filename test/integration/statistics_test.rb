require "test_helper"

class StatisticsTest < ActionDispatch::IntegrationTest
  setup do
    @user = create_test_user
    sign_in_as(@user)
    @source = QuestionSource.create!(name: "Statistics", repository_url: "https://example.test/stats", revision: "test",
      official_reference: "Test", license: "Test", dataset_sha256: "test", imported_at: Time.current)
    @category = DrivingCategory.create!(code: "B")
    @section = @source.sections.create!(code: "44", name: "Категорія B", position: 1)
    @section.driving_categories << @category
    @first = create_question(1)
    @second = create_question(2)
    @unanswered = create_question(3)
    2.times { @first.answer_options.find_by!(correct: false).answer_attempts.create!(user: @user, created_at: 3.days.ago) }
    @first.correct_option.answer_attempts.create!(user: @user, created_at: 3.days.ago)
    @second.correct_option.answer_attempts.create!(user: @user, created_at: 1.hour.ago)
    exam = Exam.create!(question_source: @source, driving_category: @category, user: @user, started_at: 3.days.ago)
    exam.exam_questions.create!(question: @first, position: 1, answer_option: @first.answer_options.find_by!(correct: false), correct: false, answered_at: 2.days.ago)
    exam.exam_questions.create!(question: @second, position: 2, answer_option: @second.correct_option, correct: true, answered_at: Time.current)
    exam.exam_questions.create!(question: @unanswered, position: 3)
  end

  test "practice and exam answers are counted together without multiplying joined rows" do
    statistics = QuestionStatistics.new(user: @user)
    assert_equal({ questions: 2, attempts: 6, mistakes: 3 }, statistics.summary)
    row = statistics.find_question(@first.id)
    assert_equal 4, row.attempts_count
    assert_equal 3, row.incorrect_count
    assert_equal 1, row.correct_count
    refute_includes statistics.questions.pluck(:id), @unanswered.id
  end

  test "statistics can sort by recency or most wrong answers" do
    get statistics_path
    assert_response :success
    assert_select ".statistics-question-row:first-child", text: /Питання 2/
    get statistics_path(sort: "mistakes")
    assert_response :success
    assert_select ".statistics-question-row:first-child", text: /Питання 1/
  end

  test "category search and mistakes filters apply to rows and totals" do
    assert_equal 2, QuestionStatistics.new(user: @user, category: "B").summary[:questions]
    assert_equal 0, QuestionStatistics.new(user: @user, category: "A").summary[:questions]
    assert_equal [@first.id], QuestionStatistics.new(user: @user, mistakes_only: true).questions.pluck(:id)
    assert_equal [@second.id], QuestionStatistics.new(user: @user, query: "Питання 2").questions.pluck(:id)
    assert_equal 0, QuestionStatistics.new(user: @user, query: "%_").summary[:questions]
  end

  test "opening statistics and question review does not add answers" do
    summary = QuestionStatistics.new(user: @user).summary
    2.times do
      get statistics_path
      assert_response :success
      get statistics_question_path(@first)
      assert_response :success
      assert_select ".answer-correct", count: 1
    end
    assert_equal summary, QuestionStatistics.new(user: @user).summary
    get statistics_question_path(@unanswered)
    assert_response :not_found
  end

  test "a profile cannot see another profile's statistics or question history" do
    other = create_test_user(login: "other")
    assert_equal({ questions: 0, attempts: 0, mistakes: 0 }, QuestionStatistics.new(user: other).summary)
    @second.correct_option.answer_attempts.create!(user: other)
    assert_equal({ questions: 1, attempts: 1, mistakes: 0 }, QuestionStatistics.new(user: other).summary)
    assert_equal({ questions: 2, attempts: 6, mistakes: 3 }, QuestionStatistics.new(user: @user).summary)
    delete session_path
    sign_in_as(other)
    get statistics_question_path(@first)
    assert_response :not_found
    get statistics_question_path(@second)
    assert_response :success
    assert_select "main", text: /Відповідей: 1/
  end

  private

  def create_question(number)
    @section.questions.create!(source_key: "44-#{number}", number: number, body: "Питання #{number}", source_page: 1, verification_status: "manual").tap do |question|
      question.answer_options.create!(position: 1, body: "Так", correct: true)
      question.answer_options.create!(position: 2, body: "Ні", correct: false)
    end
  end
end
