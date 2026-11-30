require "test_helper"
require Rails.root.join("db/migrate/20261130000000_adopt_canonical_question_bank")

class CanonicalQuestionBankMigrationTest < ActiveSupport::TestCase
  setup do
    @snapshot = JSON.parse(Rails.root.join("db/data/20261130000000_canonical_question_bank.json").read)
    @source = Pdr::ImportDataset.new.call
    @snapshot.fetch("changes").each do |change|
      row = change.fetch("before")
      question = @source.questions.find_by!(source_key: row.fetch("id"))
      question.answer_options.update_all(correct: false)
      question.answer_options.find_by!(position: row.fetch("correctNumber")).update!(correct: true)
      question.update!(source_payload: row, verification_status: row.fetch("verified"),
        needs_review: %w[brut-only brut-unconfirmed].include?(row.fetch("verified")))
    end
    @source.update!(dataset_sha256: @snapshot.fetch("source").fetch("dataset_sha256"))
    @migration = AdoptCanonicalQuestionBank.new
  end

  test "upgrades original data in place and preserves historical grading and references" do
    question = @source.questions.find_by!(source_key: "62-6")
    user = User.create!(login: "canonical-upgrade", password: "1")
    option = question.correct_option
    attempt = option.answer_attempts.create!(user: user)
    category = DrivingCategory.find_by!(code: "T")
    exam = @source.exams.create!(user: user, driving_category: category, started_at: Time.current)
    item = exam.exam_questions.create!(question: question, position: 1, answer_option: option, correct: true, answered_at: Time.current)
    history = [attempt.attributes, item.attributes]
    ids = [@source.id, question.id, question.answer_options.order(:position).pluck(:id)]

    @migration.up
    assert_equal 4, question.reload.correct_option.position
    assert_equal "official-pdf", question.verification_status
    assert_equal ids, [@source.reload.id, question.id, question.answer_options.order(:position).pluck(:id)]
    assert_equal history, [attempt.reload.attributes, item.reload.attributes]
    assert_equal Pdr::Dataset.new.checksum, @source.dataset_sha256
    assert question.guidance
    assert_equal @source.id, Pdr::ImportDataset.new.call.id
    assert_equal 2, @source.questions.where(needs_review: true).count
    @migration.up
    assert_equal history, [attempt.reload.attributes, item.reload.attributes]
  end

  test "accepts already corrected legacy answers" do
    question = @source.questions.find_by!(source_key: "62-6")
    question.answer_options.update_all(correct: false)
    question.answer_options.find_by!(position: 4).update!(correct: true)
    question.update!(verification_status: "official-pdf", needs_review: false)
    @migration.up
    assert_equal 4, question.reload.correct_option.position
    assert_equal Pdr::Dataset.new.checksum, @source.reload.dataset_sha256
  end

  test "rejects unknown checksums without touching questions" do
    @source.update!(dataset_sha256: "customized")
    assert_raises(ActiveRecord::MigrationError) { @migration.up }
    assert_equal 1, @source.questions.find_by!(source_key: "62-6").correct_option.position
  end

  test "validates all changes before writing any of them" do
    @source.questions.find_by!(source_key: "63-12").update!(body: "Custom text")
    assert_raises(ActiveRecord::MigrationError) { @migration.up }
    assert_equal 1, @source.questions.find_by!(source_key: "62-6").correct_option.position
    assert_equal @snapshot.fetch("source").fetch("dataset_sha256"), @source.reload.dataset_sha256
  end

  test "fresh installation has nothing to upgrade" do
    @source.update!(revision: "another-edition")
    assert_nothing_raised { @migration.up }
  end
end
