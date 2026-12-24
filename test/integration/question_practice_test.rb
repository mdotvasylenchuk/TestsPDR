require "test_helper"

class QuestionPracticeTest < ActionDispatch::IntegrationTest
  setup do
    @user = create_test_user
    sign_in_as(@user)
    source = QuestionSource.create!(name: "Test", repository_url: "https://example.test", revision: "test",
      official_reference: "Test", license: "Test", dataset_sha256: "test", imported_at: Time.current)
    category = DrivingCategory.create!(code: "B")
    section = source.sections.create!(code: "1", name: "Загальні положення", position: 1)
    section.driving_categories << category
    @question = section.questions.create!(source_key: "1-1", number: 1, body: "Тестове питання?", source_page: 1, verification_status: "manual")
    @correct = @question.answer_options.create!(position: 1, body: "Правильний варіант", correct: true)
    @wrong = @question.answer_options.create!(position: 2, body: "Інший варіант", correct: false)
  end

  test "correct answer is hidden until submitted" do
    get question_path(@question)
    assert_response :success
    assert_select ".answer-correct", count: 0
    assert_select "input[type=radio]", count: 2
  end

  test "profile category persists across sessions and filters topics and questions" do
    category = DrivingCategory.create!(code: "C")
    section = @question.section.question_source.sections.create!(code: "2", name: "Вантажівки", position: 2)
    section.driving_categories << category
    question = section.questions.create!(source_key: "2-1", number: 1, body: "Питання для C", source_page: 2, verification_status: "manual")

    patch profile_path, params: { user: { study_category: "C", login: "unchanged" } }
    assert_redirected_to root_path
    assert_equal "C", @user.reload.study_category
    assert_equal "tester", @user.login
    delete session_path
    sign_in_as(@user)

    get root_path
    assert_select "a[href=?][aria-label=?]", edit_profile_path, "Змінити категорію C", text: "Категорія C"
    assert_select 'form[action="/exams"] input[name="category"][value="C"]', count: 2
    assert_select ".topic-row", text: /Вантажівки/
    assert_select ".topic-row", text: /Загальні положення/, count: 0
    get questions_path
    assert_response :success
    assert_select "h1", text: "Питання для категорії C"
    assert_select ".topic-row", count: 1, text: /Питання для C/
    get question_path(question)
    assert_response :success
    get question_path(@question)
    assert_response :not_found
    get question_path(@question, category: "B")
    assert_response :success
    assert_equal "C", @user.reload.study_category
  end

  test "invalid profile category leaves the saved choice intact" do
    patch profile_path, params: { user: { study_category: "invalid" } }
    assert_response :unprocessable_entity
    assert_equal "B", @user.reload.study_category
  end

  test "answer is checked and recorded on the server" do
    assert_difference "AnswerAttempt.count", 1 do
      post question_answer_attempts_path(@question), params: { answer_option_id: @wrong.id }
    end
    assert_response :see_other
    follow_redirect!
    assert_response :success
    assert_select ".answer-correct", text: /Правильний варіант/
    assert_select ".answer-incorrect", text: /Інший варіант/
    refute AnswerAttempt.last.correct?
  end

  test "an option from another question cannot be submitted" do
    other = @question.section.questions.create!(source_key: "1-2", number: 2, body: "Інше питання?", source_page: 1, verification_status: "manual")
    foreign_option = other.answer_options.create!(position: 1, body: "Чужий варіант", correct: true)
    assert_no_difference "AnswerAttempt.count" do
      post question_answer_attempts_path(@question), params: { answer_option_id: foreign_option.id }
    end
    assert_response :see_other
  end

  test "missing answer and search wildcards are handled" do
    post question_answer_attempts_path(@question)
    assert_response :see_other
    get questions_path(q: "%_")
    assert_response :success
    assert_select ".topic-row", count: 0
  end

  test "turbo frame response contains the same question frame" do
    post question_answer_attempts_path(@question), params: { answer_option_id: @correct.id }, headers: { "Turbo-Frame" => "question_#{@question.id}" }
    follow_redirect!
    assert_select "turbo-frame#question_#{@question.id} .answer-correct", count: 1
  end
  test "another profile cannot view a private practice result" do
    attempt = @wrong.answer_attempts.create!(user: @user)
    other = create_test_user(login: "other")
    delete session_path
    sign_in_as(other)
    get question_path(@question, attempt_id: attempt.id)
    assert_response :not_found
  end

end
