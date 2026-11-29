require "test_helper"

class PdrCorrectOfficialAnswersTest < ActiveSupport::TestCase
  setup do
    @dataset = Pdr::Dataset.new
    @source = QuestionSource.create!(name: "Correction test", repository_url: @dataset.manifest.fetch("repository"),
      revision: @dataset.manifest.fetch("revision"), official_reference: "Test", license: "Test",
      dataset_sha256: @dataset.checksum, imported_at: Time.current)
    @questions = %w[62-6 53-39].to_h do |id|
      row = @dataset.questions.find { |entry| entry["id"] == id }
      section = @source.sections.create!(code: row["section"], name: "Test", position: row["section"].to_i)
      question = section.questions.create!(source_key: id, number: row["number"], body: row["text"].squish,
        source_page: row["page"], source_payload: row, verification_status: row["verified"], needs_review: true)
      row["options"].each_with_index do |body, index|
        question.answer_options.create!(body: body.squish, position: index + 1, correct: index == row["correctIndex"])
      end
      [id, question]
    end
    @manifest = { "source" => { "repository" => @source.repository_url, "revision" => @source.revision,
      "dataset_sha256" => @source.dataset_sha256 }, "entries" => [
      { "id" => "62-6", "correct_number" => 4, "needs_review" => false },
      { "id" => "53-39", "correct_number" => nil, "needs_review" => true }
    ] }
  end

  test "preview lists changes without changing answers or verification" do
    before = @questions.values.map { |question| [question.attributes, question.answer_options.map(&:attributes)] }
    result = run_correction
    assert_equal 2, result.count { |entry| entry[:changed] }
    assert_equal before, @questions.values.map { |question| [question.reload.attributes, question.answer_options.reload.map(&:attributes)] }
  end

  test "apply corrects answer in place while preserving original payload and historical grading" do
    question = @questions.fetch("62-6")
    option_ids = question.answer_options.pluck(:id)
    old_payload = question.source_payload.deep_dup
    user = User.create!(login: "correction-test", password: "1")
    attempt = question.correct_option.answer_attempts.create!(user: user)
    exam = @source.exams.create!(user: user, driving_category: DrivingCategory.create!(code: "T"), started_at: Time.current)
    exam_item = exam.exam_questions.create!(question: question, position: 1, answer_option: question.correct_option,
      correct: true, answered_at: Time.current)
    historical_exam = exam_item.attributes
    assert attempt.correct?

    run_correction(apply: true)
    assert_equal 4, question.reload.correct_option.position
    assert_equal option_ids, question.answer_options.pluck(:id)
    assert_equal old_payload, question.source_payload
    refute question.needs_review?
    assert_equal "official-pdf", question.verification_status
    assert attempt.reload.correct?
    assert_equal option_ids.first, attempt.answer_option_id
    assert_equal historical_exam, exam_item.reload.attributes
    assert_equal 1, @questions.fetch("53-39").reload.correct_option.position
    assert @questions.fetch("53-39").needs_review?
    assert_equal "official-review", @questions.fetch("53-39").verification_status
    assert run_correction(apply: true).none? { |entry| entry[:changed] }
  end

  test "rejects a changed edition" do
    @source.update!(dataset_sha256: "other")
    assert_raises(Pdr::CorrectOfficialAnswers::UnsafeCorrection) { run_correction(apply: true) }
    assert_equal 1, @questions.fetch("62-6").reload.correct_option.position
  end

  test "validates every question before changing the database" do
    @questions.fetch("53-39").answer_options.last.update!(body: "Changed option")
    assert_raises(Pdr::CorrectOfficialAnswers::UnsafeCorrection) { run_correction(apply: true) }
    assert_equal 1, @questions.fetch("62-6").reload.correct_option.position
    assert_equal "brut-only", @questions.fetch("62-6").verification_status
  end

  test "a database failure during application rolls back preceding writes" do
    ApplicationRecord.connection.add_check_constraint(:questions,
      "source_key <> '53-39' OR verification_status <> 'official-review'", name: "test_correction_write_failure")
    assert_raises(ActiveRecord::StatementInvalid) do
      ApplicationRecord.transaction(requires_new: true) { run_correction(apply: true) }
    end
    assert_equal 1, @questions.fetch("62-6").reload.correct_option.position
    assert_equal "brut-only", @questions.fetch("62-6").verification_status
  end

  test "rejects corrections authored for a different source dataset" do
    @manifest["source"]["revision"] = "other-revision"
    assert_raises(Pdr::CorrectOfficialAnswers::UnsafeCorrection) { run_correction(apply: true) }
  end

  test "rejects changed question body and changed original payload" do
    question = @questions.fetch("62-6")
    original_body = question.body
    question.update!(body: "Changed question")
    assert_raises(Pdr::CorrectOfficialAnswers::UnsafeCorrection) { run_correction(apply: true) }
    question.update!(body: original_body, source_payload: { "id" => "62-6" })
    assert_raises(Pdr::CorrectOfficialAnswers::UnsafeCorrection) { run_correction(apply: true) }
    assert_equal 1, question.reload.correct_option.position
  end

  test "rejects an unexpected previously edited answer" do
    question = @questions.fetch("62-6")
    question.answer_options.update_all(correct: false)
    question.answer_options.find_by!(position: 2).update!(correct: true)
    assert_raises(Pdr::CorrectOfficialAnswers::UnsafeCorrection) { run_correction(apply: true) }
    assert_equal 2, question.reload.correct_option.position
  end

  private

  def run_correction(apply: false)
    Pdr::CorrectOfficialAnswers.new(source: @source, dataset: @dataset, manifest: @manifest).call(apply: apply)
  end
end
