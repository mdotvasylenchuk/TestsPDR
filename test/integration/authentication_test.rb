require "test_helper"

class AuthenticationTest < ActionDispatch::IntegrationTest
  test "private pages require signing in" do
    get root_path
    assert_redirected_to new_session_path
    get statistics_path
    assert_redirected_to new_session_path
    get new_session_path
    assert_response :success
    assert_select "input[name=login]", count: 1
    assert_select "input[type=email]", count: 0
  end

  test "signup login and logout work without an email and with a short password" do
    assert_difference "User.count", 1 do
      post registration_path, params: { user: { login: "  First  ", password: "1", password_confirmation: "1" } }
    end
    assert_response :see_other
    user = User.find_by!(login: "first")
    get root_path
    assert_response :success
    assert_select "nav", text: /first/
    delete session_path
    assert_redirected_to new_session_path
    assert_equal 0, user.sessions.count
    get statistics_path
    assert_redirected_to new_session_path
    post session_path, params: { login: " FIRST ", password: "1" }
    assert_response :see_other
    get statistics_path
    assert_response :success
  end

  test "invalid signup and wrong credentials do not sign in" do
    post registration_path, params: { user: { login: "bad login", password: "1", password_confirmation: "2" } }
    assert_response :unprocessable_entity
    assert_equal 0, User.count
    post session_path, params: { login: "missing", password: "1" }
    assert_redirected_to new_session_path
    post session_path, params: {}
    assert_redirected_to new_session_path
  end

  test "only the first registered profile claims existing anonymous history" do
    source = QuestionSource.create!(name: "Legacy", repository_url: "https://example.test/legacy", revision: "test",
      official_reference: "Test", license: "Test", dataset_sha256: "test", imported_at: Time.current)
    category = DrivingCategory.create!(code: "B")
    section = source.sections.create!(code: "1", name: "Загальні", position: 1)
    section.driving_categories << category
    question = section.questions.create!(source_key: "1-1", number: 1, body: "Питання?", source_page: 1, verification_status: "manual")
    option = question.answer_options.create!(position: 1, body: "Так", correct: true)
    now = Time.current
    Exam.insert_all!([{ question_source_id: source.id, driving_category_id: category.id, user_id: nil,
      mode: "exam", started_at: now, created_at: now, updated_at: now }])
    AnswerAttempt.insert_all!([{ answer_option_id: option.id, user_id: nil, correct: true, created_at: now, updated_at: now }])

    post registration_path, params: { user: { login: "owner", password: "1", password_confirmation: "1" } }
    assert_response :see_other
    first = User.find_by!(login: "owner")
    assert_equal [first.id], Exam.distinct.pluck(:user_id)
    assert_equal [first.id], AnswerAttempt.distinct.pluck(:user_id)
    delete session_path
    post registration_path, params: { user: { login: "second", password: "1", password_confirmation: "1" } }
    assert_response :see_other
    second = User.find_by!(login: "second")
    assert_equal 0, second.exams.count
    assert_equal 0, second.answer_attempts.count
    assert_equal [first.id], Exam.distinct.pluck(:user_id)
  end
end
