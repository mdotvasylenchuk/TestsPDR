require "test_helper"

class PdrImportDatasetTest < ActiveSupport::TestCase
  test "full import is repeatable and preserves answer history" do
    source = Pdr::ImportDataset.new.call
    assert_equal 2332, source.questions.count
    assert_equal 7512, AnswerOption.count
    assert_equal 1168, QuestionImage.count
    assert_equal 1762, source.questions.for_category("B").count
    assert_equal 4, source.questions.find_by!(source_key: "62-6").correct_option.position
    option = source.questions.first.correct_option
    user = User.create!(login: "import-test", password: "1")
    attempt = option.answer_attempts.create!(user: user)
    counts = [QuestionSource.count, Section.count, Question.count, AnswerOption.count, QuestionImage.count]

    assert_equal source.id, Pdr::ImportDataset.new.call.id
    assert_equal 4, source.questions.find_by!(source_key: "62-6").correct_option.position
    assert_equal counts, [QuestionSource.count, Section.count, Question.count, AnswerOption.count, QuestionImage.count]
    assert_equal option.id, attempt.reload.answer_option_id
    assert attempt.correct?
    assert_equal 2332, AnswerOption.where(correct: true).count
  end
end
