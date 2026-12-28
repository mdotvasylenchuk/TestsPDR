require "test_helper"

class ExamFlowTest < ActionDispatch::IntegrationTest
  setup do
    @user = create_test_user
    sign_in_as(@user)
    @source = QuestionSource.create!(name: "Exam tests", repository_url: "https://example.test/exams", revision: "test",
      official_reference: "Test", license: "Test", dataset_sha256: "test", imported_at: Time.current)
    @category = DrivingCategory.create!(code: "B")
    other_category = DrivingCategory.create!(code: "A")
    section = @source.sections.create!(code: "44", name: "Категорія B", position: 1)
    section.driving_categories << @category
    other_section = @source.sections.create!(code: "40", name: "Категорія A", position: 2)
    other_section.driving_categories << other_category
    @eligible_ids = 25.times.map { |index| create_question(section, index + 1).id }
    @foreign_question = create_question(other_section, 1)
  end

  test "offline pack contains only eligible training material without starting an exam" do
    question = Question.find(@eligible_ids.first)
    question.update!(body: "</script><script>unexpected()</script>")
    image = Pdr::Dataset.new.questions.find { |row| row["images"].any? }.fetch("images").first
    question.question_images.create!(position: 1, source_path: image, sha256: "test")
    Question.find(@eligible_ids.last).update!(needs_review: true)
    get root_path
    assert_equal "1", response.headers["X-PDR-Ready"]
    version = css_select("[data-offline-version]").first["data-offline-version"]
    assert_no_difference ["Exam.count", "AnswerAttempt.count"] do
      get "/offline", params: { category: "B" }
    end
    assert_response :success
    assert_equal version, response.headers["X-PDR-Pack"]
    assert_includes response.headers["Cache-Control"], "no-store"
    refute_includes response.body, question.body
    refute_includes response.body, @foreign_question.body
    refute_includes response.body, "csrf-token"
    pack = JSON.parse(response.body[/const bank = (.*)$/, 1])
    assert_equal 24, pack.size
    illustrated = pack.find { |item| item["text"] == question.body }
    assert_match %r{\Adata:image/(jpeg|png);base64,}, illustrated["images"].first
    assert_equal "Правильний варіант", illustrated["options"][illustrated["correct"]]
    get "/offline", params: { category: "A" }
    assert_response :service_unavailable
  end

  test "start picks exactly twenty distinct questions from the selected category" do
    assert_difference "Exam.count", 1 do
      post exams_path, params: { category: "B" }
    end
    assert_response :see_other
    exam = Exam.last
    assert_equal @category, exam.driving_category
    assert_equal @source, exam.question_source
    assert_equal 20, exam.exam_questions.size
    ids = exam.exam_questions.pluck(:question_id)
    assert_equal 20, ids.uniq.size
    assert_empty ids - @eligible_ids
    assert_equal (1..20).to_a, exam.exam_questions.pluck(:position)

    2.times do
      get exam_path(exam)
      assert_response :success
      assert_select ".quiz-navigation .exam-number", count: 20
      assert_select ".answer-correct", count: 0
      assert_select ".answer-incorrect", count: 0
      assert_equal ids, exam.exam_questions.reload.pluck(:question_id)
    end
  end

  test "too few questions do not leave a partial exam" do
    assert_no_difference ["Exam.count", "ExamQuestion.count"] do
      post exams_path, params: { category: "A" }
    end
    assert_redirected_to sections_path(category: "A")
    follow_redirect!
    assert_select "[role=alert]", text: /щонайменше 20/
  end

  test "only the current edition contributes questions" do
    old_source = QuestionSource.create!(name: "Old", repository_url: "https://example.test/exams", revision: "old",
      official_reference: "Old", license: "Test", dataset_sha256: "old", imported_at: 1.day.ago)
    section = old_source.sections.create!(code: "44", name: "Стара база", position: 1)
    section.driving_categories << @category
    old_question = create_question(section, 1)
    post exams_path, params: { category: "B" }
    refute_includes Exam.last.exam_questions.pluck(:question_id), old_question.id
  end

  test "exam advances immediately and answered questions remain available for review" do
    exam = Exam.start!(source: @source, category: @category, user: @user)
    item = exam.exam_questions.first
    wrong = item.question.answer_options.find_by!(correct: false)
    patch exam_exam_question_path(exam, item), params: { answer_option_id: wrong.id }
    assert_response :see_other
    refute item.reload.correct
    refute exam.reload.completed?
    follow_redirect!
    assert_select "header p[aria-label=?]", "Питання 2 з 20"
    assert_select ".answer-correct", count: 0
    assert_select ".answer-incorrect", count: 0
    assert_select ".quiz-navigation .exam-number-incorrect", count: 1
    assert_select "[data-controller=exam-feedback]", count: 0

    patch exam_exam_question_path(exam, item), params: { answer_option_id: item.question.correct_option.id }
    refute item.reload.correct
    assert_equal 1, exam.exam_questions.where.not(answer_option_id: nil).count
    get exam_path(exam, position: item.position)
    assert_select "input[type=radio]", count: 0
    assert_select ".answer-correct", count: 1
    assert_select "[data-controller=exam-feedback]", count: 0
  end

  test "foreign options and items from another exam are rejected" do
    exam = Exam.start!(source: @source, category: @category, user: @user)
    item = exam.exam_questions.first
    patch exam_exam_question_path(exam, item), params: { answer_option_id: @foreign_question.correct_option.id }
    assert_redirected_to exam_path(exam, position: item.position)
    refute item.reload.answered?
    patch exam_exam_question_path(exam, item), params: {}
    refute item.reload.answered?

    other_exam = Exam.start!(source: @source, category: @category, user: @user, mode: "learning")
    patch exam_exam_question_path(exam, other_exam.exam_questions.first), params: { answer_option_id: item.question.correct_option.id }
    assert_response :not_found
    refute other_exam.exam_questions.first.answered?
  end

  test "twentieth answer finishes exam and stale submissions cannot change results" do
    exam = Exam.start!(source: @source, category: @category, user: @user)
    items = exam.exam_questions.includes(question: :answer_options).to_a
    items.each_with_index do |item, index|
      choice = index.zero? ? item.question.answer_options.detect { |option| !option.correct? } : item.question.correct_option
      patch exam_exam_question_path(exam, item), params: { answer_option_id: choice.id }
      assert_response :see_other
    end
    assert exam.reload.completed?
    assert_equal 19, exam.exam_questions.where(correct: true).count
    follow_redirect!
    assert_select "[data-controller=exam-feedback]", count: 0
    assert_select ".exam-completion h2", text: "Іспит завершено"
    assert_select ".exam-completion", text: /Правильно: 19 \/ 20/
    assert_select ".quiz-navigation .exam-number-correct", count: 19
    assert_select ".quiz-navigation .exam-number-incorrect", count: 1
    assert_select ".answer-correct", count: 1

    item = items.first
    patch exam_exam_question_path(exam, item), params: { answer_option_id: item.question.correct_option.id }
    assert_response :see_other
    refute item.reload.correct
  end

  test "leaving an unfinished exam discards its progress and prevents reopening" do
    exam = Exam.start!(source: @source, category: @category, user: @user)
    item = exam.exam_questions.first
    patch exam_exam_question_path(exam, item), params: { answer_option_id: item.question.correct_option.id }
    follow_redirect!
    assert_select "form[action=?][data-turbo-confirm]", exam_path(exam) do
      assert_select "button[aria-label=?]", "Вийти з іспиту"
    end

    delete exam_path(exam)
    assert_redirected_to sections_path(category: "B")
    refute Exam.exists?(exam.id)
    refute ExamQuestion.exists?(item.id)
    get exam_path(exam)
    assert_response :not_found
    patch exam_exam_question_path(exam, item), params: { answer_option_id: item.answer_option_id }
    assert_response :not_found

    get sections_path(category: "B")
    assert_select "a[href=?]", exam_path(exam), count: 0
    post exams_path, params: { category: "B" }
    new_exam = @user.exams.last
    refute_equal exam.id, new_exam.id
    assert new_exam.exam_questions.none?(&:answered?)
  end

  test "tab departure invalidates the exam and repeated reports are safe" do
    post exams_path, params: { category: "B", timed: "false" }
    exam = @user.exams.last
    follow_redirect!
    assert_select "[data-controller~=exam-exit][data-exam-exit-fresh-value=true]"
    assert_select ".quiz-navigation a[data-turbo-action=replace]", count: 20
    assert_select "form[data-controller=answer][data-turbo-action=replace]"

    item = exam.exam_questions.first
    patch exam_exam_question_path(exam, item), params: { answer_option_id: item.question.correct_option.id }
    follow_redirect!
    assert_select "[data-controller~=exam-exit][data-exam-exit-fresh-value=false]"

    post abandon_exam_path(exam)
    assert_response :no_content
    refute Exam.exists?(exam.id)
    refute ExamQuestion.exists?(item.id)
    post abandon_exam_path(exam)
    assert_response :no_content
    get exam_path(exam)
    assert_response :not_found
  end

  test "tab departure preserves learning sessions and completed exams" do
    learning = Exam.start!(source: @source, category: @category, user: @user, mode: "learning")
    exam = Exam.start!(source: @source, category: @category, user: @user)
    exam.update!(completed_at: Time.current)

    [learning, exam].each do |attempt|
      get exam_path(attempt)
      assert_select "[data-controller~=exam-exit]", count: 0
      post abandon_exam_path(attempt)
      assert_response :no_content
      assert Exam.exists?(attempt.id)
    end
  end

  test "starting another exam discards any previous unfinished exam" do
    exam = Exam.start!(source: @source, category: @category, user: @user)
    learning = Exam.start!(source: @source, category: @category, user: @user, mode: "learning")
    get sections_path(category: "B")
    assert_select "a[href=?]", exam_path(exam), count: 0
    assert_select "a[href=?]", exam_path(learning), count: 1

    post exams_path, params: { category: "B" }
    refute Exam.exists?(exam.id)
    assert Exam.exists?(learning.id)
    assert_equal 1, @user.exams.exam.in_progress.count
  end

  test "countdown defaults to twenty minutes and stays fixed across reloads" do
    freeze_time do
      post exams_path, params: { category: "B" }
      exam = Exam.last
      assert_equal exam.started_at + 20.minutes, exam.expires_at
      deadline = exam.expires_at
      travel 3.minutes
      get exam_path(exam)
      assert_select "[data-controller~=exam-timer]", count: 1
      assert_select "[role=timer]", text: "17:00"
      assert_equal deadline, exam.reload.expires_at
      post exams_path, params: { category: "B", timed: "false" }
      assert_nil Exam.last.expires_at
    end
  end

  test "late answers are rejected and an expired exam shows unanswered questions" do
    exam = Exam.start!(source: @source, category: @category, user: @user, timed: true)
    item = exam.exam_questions.first
    travel_to exam.expires_at + 1.second do
      patch exam_exam_question_path(exam, item), params: { answer_option_id: item.question.correct_option.id }
      assert_response :see_other
      refute item.reload.answered?
      assert exam.reload.timed_out?
      assert_equal exam.expires_at, exam.completed_at
      follow_redirect!
      assert_select ".exam-completion h2", text: "Час вичерпано"
      assert_select ".exam-completion", text: /Без відповіді: 20/
    end
  end

  test "expiry endpoint cannot finish an exam early but finishes it when due" do
    exam = Exam.start!(source: @source, category: @category, user: @user, timed: true)
    post expire_exam_path(exam)
    refute exam.reload.completed?
    travel_to exam.expires_at + 1.second do
      post expire_exam_path(exam)
      assert exam.reload.timed_out?
    end
  end

  test "third mistake finishes immediately on the same question and blocks later answers" do
    exam = Exam.start!(source: @source, category: @category, user: @user)
    items = exam.exam_questions.includes(question: :answer_options).to_a
    items.first(3).each_with_index do |item, index|
      wrong = item.question.answer_options.detect { |option| !option.correct? }
      patch exam_exam_question_path(exam, item), params: { answer_option_id: wrong.id }
      follow_redirect!
      assert_response :success
      assert_select ".quiz-navigation .exam-number-incorrect", count: index + 1
      assert_equal index == 2, exam.reload.completed?
    end
    assert_select ".exam-completion h2", text: "Іспит завершено: третя помилка"
    assert_select ".exam-completion a[href='#exam-answers']", text: "Переглянути відповіді"
    assert_select "[data-controller=exam-feedback]", count: 0
    assert_select "input[type=radio]", count: 0
    assert_select "header p[aria-label=?]", "Питання 3 з 20"
    assert_equal 3, exam.exam_questions.where(correct: false).count

    next_item = items[3]
    patch exam_exam_question_path(exam, next_item), params: { answer_option_id: next_item.question.correct_option.id }
    refute next_item.reload.answered?
    get exam_path(exam, position: 10)
    assert_response :success
    assert_select "header p[aria-label=?]", "Питання 10 з 20"
    assert_select "input[type=radio]", count: 0
    assert_select ".answer-correct", count: 1
    get exam_path(exam, position: items.first.position)
    assert_response :success
    assert_select ".answer-incorrect", count: 1
    assert_select ".answer-correct", count: 1
    assert_select "input[type=radio]", count: 0
    assert_select ".quiz-navigation .exam-number-incorrect", count: 3
  end

  test "learning ignores timers and error limits and pauses after every answer" do
    post exams_path, params: { category: "B", mode: "learning", timed: "true" }
    exam = @user.exams.last
    assert exam.learning?
    assert_nil exam.expires_at
    items = exam.exam_questions.includes(question: :answer_options).to_a
    items.each_with_index do |item, index|
      wrong = item.question.answer_options.detect { |option| !option.correct? }
      patch exam_exam_question_path(exam, item), params: { answer_option_id: wrong.id }
      assert_redirected_to exam_path(exam, position: item.position)
      assert_equal index == 19, exam.reload.completed?
      if index == 2
        follow_redirect!
        assert_select ".answer-incorrect", count: 1
        assert_select ".answer-correct", count: 1
        assert_select "header p[aria-label=?]", "Питання 3 з 20"
        assert_select "[data-controller~=exam-timer]", count: 0
      end
    end
    follow_redirect!
    assert_select ".exam-completion h2", text: "Навчання завершено"
    assert_equal 20, exam.exam_questions.where(correct: false).count
  end

  test "new learning sessions skip questions assigned in recent learning sessions when possible" do
    section = @source.sections.find_by!(code: "44")
    (26..60).each { |number| create_question(section, number) }

    seen = []
    3.times do
      post exams_path, params: { category: "B", mode: "learning" }
      exam = @user.exams.last
      assert_redirected_to exam_path(exam)
      ids = exam.exam_questions.pluck(:question_id)
      assert_equal 20, ids.uniq.size
      assert_empty ids & seen
      seen.concat(ids)
    end
  end

  test "learning uses all fresh questions and repeats only as many as needed in a small bank" do
    post exams_path, params: { category: "B", mode: "learning" }
    previous = @user.exams.last
    previous.update!(completed_at: Time.current)
    previous_ids = previous.exam_questions.pluck(:question_id)

    post exams_path, params: { category: "B", mode: "learning" }
    ids = @user.exams.last.exam_questions.pluck(:question_id)
    assert_equal 20, ids.uniq.size
    assert_equal (@eligible_ids - previous_ids).sort, (ids - previous_ids).sort
    assert_equal 15, (ids & previous_ids).size

    post exams_path, params: { category: "B", mode: "learning" }
    next_ids = @user.exams.last.exam_questions.pluck(:question_id)
    assert_equal (previous_ids - ids).sort, (next_ids - ids).sort
  end

  test "reopening a stale attempt with three saved mistakes completes it before another answer" do
    exam = Exam.start!(source: @source, category: @category, user: @user)
    items = exam.exam_questions.includes(question: :answer_options).to_a
    items.first(3).each do |item|
      wrong = item.question.answer_options.detect { |option| !option.correct? }
      item.update!(answer_option: wrong, correct: false, answered_at: Time.current)
    end

    get exam_path(exam)
    assert_response :success
    assert exam.reload.completed?
    assert_select ".exam-completion h2", text: "Іспит завершено: третя помилка"
    assert_select "input[type=radio]", count: 0
    assert_select ".quiz-navigation .exam-number-incorrect", count: 3
    assert_select "meta[name=turbo-cache-control][content=no-cache]"

    fourth = items[3]
    patch exam_exam_question_path(exam, fourth), params: { answer_option_id: fourth.question.correct_option.id }
    refute fourth.reload.answered?
    follow_redirect!
    assert_select ".exam-completion", count: 1
    assert_select "input[type=radio]", count: 0
  end

  test "other profiles cannot view answer or expire a session" do
    exam = Exam.start!(source: @source, category: @category, user: @user, timed: true)
    item = exam.exam_questions.first
    other = create_test_user(login: "other")
    delete session_path
    sign_in_as(other)
    get exam_path(exam)
    assert_response :not_found
    patch exam_exam_question_path(exam, item), params: { answer_option_id: item.question.correct_option.id }
    assert_response :not_found
    post expire_exam_path(exam)
    assert_response :not_found
    delete exam_path(exam)
    assert_response :not_found
    post abandon_exam_path(exam)
    assert_response :no_content
    assert Exam.exists?(exam.id)
    refute exam.reload.completed?
    refute item.reload.answered?
    get root_path
    assert_select "a[href=?]", exam_path(exam), count: 0
  end

  test "mistake review requires three correct review answers and any wrong answer resets it" do
    question = Question.find(@eligible_ids.first)
    wrong = question.answer_options.find_by!(correct: false)
    post question_answer_attempts_path(question), params: { answer_option_id: wrong.id }
    review = @user.mistake_reviews.find_by!(question: question)
    assert_equal 0, review.points

    answer_review = lambda do |option|
      post exams_path, params: { category: "B", mode: "mistakes" }
      session = Exam.last
      assert session.mistakes?
      refute session.timed?
      assert_equal [question.id], session.exam_questions.pluck(:question_id)
      item = session.exam_questions.first
      patch exam_exam_question_path(session, item), params: { answer_option_id: option.id }
      assert session.reload.completed?
      follow_redirect!
      assert_select "header p[aria-label=?]", "Питання 1 з 1"
      assert_select ".exam-completion", text: /Роботу над помилками завершено/
      patch exam_exam_question_path(session, item), params: { answer_option_id: option.id }
      item.reload
    end

    assert_equal 1, answer_review.call(question.correct_option).mistake_points
    assert_equal 1, review.reload.points
    post question_answer_attempts_path(question), params: { answer_option_id: question.correct_option.id }
    assert_equal 1, review.reload.points
    assert_equal 2, answer_review.call(question.correct_option).mistake_points
    post question_answer_attempts_path(question), params: { answer_option_id: wrong.id }
    assert_equal 0, review.reload.points
    assert_equal 1, answer_review.call(question.correct_option).mistake_points
    assert_equal 0, answer_review.call(wrong).mistake_points
    3.times { |index| assert_equal index + 1, answer_review.call(question.correct_option).mistake_points }
    assert_equal 3, review.reload.points
    assert_no_difference "Exam.count" do
      post exams_path, params: { category: "B", mode: "mistakes" }
    end
    assert_redirected_to sections_path(category: "B")
    post question_answer_attempts_path(question), params: { answer_option_id: wrong.id }
    assert_equal 0, review.reload.points
  end

  test "exam and learning answers reset mistake points only when wrong" do
    %w[exam learning].each do |mode|
      session = Exam.start!(source: @source, category: @category, user: @user, mode: mode)
      correct_item, wrong_item = session.exam_questions.first(2)
      [correct_item, wrong_item].each do |item|
        @user.mistake_reviews.find_or_initialize_by(question_id: item.question_id).update!(points: 2)
      end
      session.answer!(exam_question_id: correct_item.id, answer_option_id: correct_item.question.correct_option.id)
      assert_equal 2, @user.mistake_reviews.find_by!(question_id: correct_item.question_id).points
      session.answer!(exam_question_id: wrong_item.id, answer_option_id: wrong_item.question.answer_options.find_by!(correct: false).id)
      assert_equal 0, @user.mistake_reviews.find_by!(question_id: wrong_item.question_id).points
    end
  end

  test "mistake review samples twenty eligible distinct questions and retains abandoned exam mistakes" do
    exam = Exam.start!(source: @source, category: @category, user: @user)
    item = exam.exam_questions.first
    wrong = item.question.answer_options.find_by!(correct: false)
    patch exam_exam_question_path(exam, item), params: { answer_option_id: wrong.id }
    delete exam_path(exam)
    assert_equal 0, @user.mistake_reviews.find_by!(question_id: item.question_id).points

    Question.where(id: @eligible_ids).find_each do |question|
      question.answer_options.find_by!(correct: false).answer_attempts.create!(user: @user)
    end
    @foreign_question.answer_options.find_by!(correct: false).answer_attempts.create!(user: @user)
    review = Exam.start!(source: @source, category: @category, user: @user, mode: "mistakes")
    assert_equal 20, review.exam_questions.count
    assert_equal 20, review.exam_questions.pluck(:question_id).uniq.size
    assert_empty review.exam_questions.pluck(:question_id) - @eligible_ids
    first = review.exam_questions.first
    review.answer!(exam_question_id: first.id, answer_option_id: first.question.correct_option.id)
    refute review.reload.completed?
    assert_equal 1, @user.mistake_reviews.find_by!(question_id: first.question_id).points
    get root_path
    assert_select "a[href=?]", exam_path(review), text: /Продовжити роботу над помилками/
  end

  private

  def create_question(section, number)
    section.questions.create!(source_key: "#{section.code}-#{number}", number: number, body: "Питання #{section.code}-#{number}?", source_page: 1, verification_status: "manual").tap do |question|
      question.answer_options.create!(position: 1, body: "Правильний варіант", correct: true)
      question.answer_options.create!(position: 2, body: "Інший варіант", correct: false)
    end
  end
end
