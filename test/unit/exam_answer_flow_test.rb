ENV["RAILS_ENV"] ||= "test"
require_relative "../../config/environment"
require "minitest/autorun"
require "minitest/mock"

# Exercise the real Exam answer/completion methods without PostgreSQL.
# Only persistence and locking are replaced; the answer policy is production code.
class ExamAnswerFlowTest < Minitest::Test
  Option = Struct.new(:id, :correct) do
    def correct? = correct
  end
  Question = Struct.new(:answer_options)
  Item = Struct.new(:id, :question, :answer_option, :correct, :answered_at) do
    def answer_option_id = answer_option&.id
    def answered? = answer_option_id.present?
    def update!(attributes) = attributes.each { |key, value| public_send("#{key}=", value) }
  end

  class Rows
    def initialize(rows, grouped: false)
      @rows, @grouped = rows, grouped
    end
    def find(id) = @rows.find { |row| row.id == id.to_i } || raise(ActiveRecord::RecordNotFound)
    def find_by(id:) = @rows.find { |row| row.id == id.to_i }
    def where(attributes = nil)
      return self if attributes.nil?
      self.class.new(@rows.select { |row| attributes.all? { |key, value| row.public_send(key) == value } })
    end
    def not(attributes) = self.class.new(@rows.reject { |row| attributes.all? { |key, value| row.public_send(key) == value } })
    def group(_column) = self.class.new(@rows, grouped: true)
    def count = @grouped ? @rows.group_by(&:correct).transform_values(&:size) : @rows.size
  end

  def setup
    @items = (1..20).map do |id|
      options = Rows.new([Option.new(id * 10, true), Option.new(id * 10 + 1, false)])
      Item.new(id, Question.new(options))
    end
    @exam = Exam.allocate
    @exam.define_singleton_method(:id) { 42 }
    @exam.define_singleton_method(:completed?) { @saved_completion.present? }
    @exam.define_singleton_method(:completed_at) { @saved_completion }
    @exam.define_singleton_method(:exam?) { !@learning }
    @exam.define_singleton_method(:mistakes?) { false }
    @exam.define_singleton_method(:expired?) { |at:| false }
    @exam.define_singleton_method(:update!) do |attributes|
      raise "Completion must be saved under the exam lock" unless @locked
      @saved_completion = attributes.fetch(:completed_at)
    end
    @exam.define_singleton_method(:with_lock) do |&block|
      @locked = true
      begin
        block.call
      ensure
        @locked = false
      end
    end
    rows = Rows.new(@items)
    @exam.define_singleton_method(:exam_questions) { rows }
  end

  def test_third_wrong_answer_finishes_even_when_correct_answers_are_interleaved
    with_saved_answers do
      [false, true, false, true, false].each_with_index do |correct, index|
        answer(index + 1, correct: correct)
        assert_equal index == 4, @exam.completed?
      end
      assert_equal 3, @items.count { |item| item.correct == false }
      assert_equal 5, @items.count(&:answered?)
      finished_at = @exam.completed_at
      assert_raises(Exam::AlreadyCompleted) { answer(6, correct: true) }
      refute @items[5].answered?
      assert_equal finished_at, @exam.completed_at
    end
  end

  def test_retry_does_not_count_one_wrong_answer_twice
    with_saved_answers do
      3.times { answer(1, correct: false) }
      refute @exam.completed?
      assert_equal 1, @items.count(&:answered?)
      answer(2, correct: false)
      refute @exam.completed?
      answer(3, correct: false)
      assert @exam.completed?
    end
  end

  def test_saved_third_mistake_is_recovered_before_another_answer_is_accepted
    with_saved_answers do
      3.times { |index| save_answer(index + 1, correct: false) }
      assert_nil answer(4, correct: true)
      assert @exam.completed?
      refute @items[3].answered?
    end
  end

  def test_opening_an_unfinished_attempt_with_three_saved_mistakes_finishes_it
    with_saved_answers do
      3.times { |index| save_answer(index + 1, correct: false) }
      assert @exam.finish_if_failed!
      assert @exam.completed?
      refute @exam.finish_if_failed!
    end
  end

  def test_learning_allows_twenty_wrong_answers
    @exam.instance_variable_set(:@learning, true)
    with_saved_answers do
      20.times do |index|
        answer(index + 1, correct: false)
        assert_equal index == 19, @exam.completed?
      end
    end
  end

  private

  def with_saved_answers(&block)
    rows = Rows.new(@items)
    ExamQuestion.stub(:where, ->(exam_id:) { raise "Wrong exam" unless exam_id == 42; rows }, &block)
  end

  def answer(id, correct:)
    @exam.answer!(exam_question_id: id, answer_option_id: id * 10 + (correct ? 0 : 1))
  end

  def save_answer(id, correct:)
    item = @items.fetch(id - 1)
    item.update!(answer_option: item.question.answer_options.find_by(id: id * 10 + (correct ? 0 : 1)), correct: correct, answered_at: Time.current)
  end
end
