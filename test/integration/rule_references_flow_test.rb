require "test_helper"

class RuleReferencesFlowTest < ActionDispatch::IntegrationTest
  setup do
    @user = create_test_user
    sign_in_as(@user)
    @dataset = Pdr::Dataset.new
    @source = QuestionSource.create!(name: "Rule references", repository_url: @dataset.manifest.fetch("repository"),
      revision: @dataset.manifest.fetch("revision"), dataset_sha256: @dataset.checksum,
      official_reference: "Test", license: "Test", imported_at: Time.current)
    @category = DrivingCategory.create!(code: "B")
    section = @source.sections.create!(code: "23", name: "Буксирування", position: 1)
    section.driving_categories << @category
    @dataset.questions.select { |row| row.fetch("section") == "23" }.each { |row| create_question(section, row) }
    @question = section.questions.find_by!(source_key: "23-2")
  end

  test "practice reveals a specific rule only after a wrong answer and hides it on retry" do
    get question_path(@question)
    assert_select ".rule-references", count: 0
    refute_includes response.body, "green-way.com.ua"
    post question_answer_attempts_path(@question), params: { answer_option_id: @question.answer_options.find_by!(correct: false).id }
    follow_redirect!
    assert_select '.rule-references a[href="https://green-way.com.ua/uk/dovidniki/pdr-slider/rozdil-23/punkt-3"]', count: 1
    get question_path(@question)
    assert_select ".rule-references", count: 0
  end

  test "exam navigation reveals references for answered questions only" do
    exam = Exam.start!(source: @source, category: @category, user: @user)
    item = exam.exam_questions.find_by!(question: @question)
    get exam_path(exam, position: item.position)
    assert_select ".rule-references", count: 0
    patch exam_exam_question_path(exam, item), params: { answer_option_id: @question.correct_option.id }
    get exam_path(exam, position: item.position)
    assert_select '.rule-references a[href="https://green-way.com.ua/uk/dovidniki/pdr-slider/rozdil-23/punkt-3"]', count: 1
    unanswered = exam.exam_questions.where(answer_option_id: nil).first
    get exam_path(exam, position: unanswered.position)
    assert_select ".rule-references", count: 0
  end

  test "statistics includes rules only for questions the user has answered" do
    get statistics_question_path(@question)
    assert_response :not_found
    @question.correct_option.answer_attempts.create!(user: @user)
    get statistics_question_path(@question)
    assert_response :success
    assert_select ".rule-references a", minimum: 1
    assert_select ".question-feedback a", text: "Повідомити про помилку в питанні"
  end

  test "medical questions explain absence of direct PDR rule without fabricated links" do
    section = @source.sections.create!(code: "37", name: "Домедична допомога", position: 2)
    section.driving_categories << @category
    question = create_question(section, @dataset.questions.find { |row| row.fetch("id") == "37-1" })
    post question_answer_attempts_path(question), params: { answer_option_id: question.correct_option.id }
    follow_redirect!
    assert_select ".question-guidance", text: /Довідка до питання/
    assert_select '.rule-references a[href*="/pdr-slider/"]', count: 0
    assert_select ".question-guidance a", minimum: 1
  end

  test "a problematic Greenway point uses the verified official alternative" do
    section = @source.sections.create!(code: "9", name: "Попереджувальні сигнали", position: 2)
    section.driving_categories << @category
    question = create_question(section, @dataset.questions.find { |row| row.fetch("id") == "9-14" })
    get question_path(question)
    refute_includes response.body, "zakon.rada.gov.ua"
    post question_answer_attempts_path(question), params: { answer_option_id: question.correct_option.id }
    follow_redirect!
    assert_select '.rule-references a[href="https://zakon.rada.gov.ua/laws/show/1306-2001-%D0%BF#n440"]', text: /Верховна Рада України/
  end

  private

  def create_question(section, row)
    section.questions.create!(source_key: row.fetch("id"), number: row.fetch("number"), body: row.fetch("text").squish,
      source_page: row.fetch("page"), verification_status: "manual").tap do |question|
      row.fetch("options").each_with_index do |body, index|
        question.answer_options.create!(position: index + 1, body: body.squish, correct: index + 1 == row.fetch("correctNumber"))
      end
    end
  end
end
