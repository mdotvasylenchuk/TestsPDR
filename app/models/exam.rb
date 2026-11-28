class Exam < ApplicationRecord
  include ExamTiming
  QUESTION_COUNT = 20
  ERROR_LIMIT = 3
  TIME_LIMIT = 20.minutes
  class NotEnoughQuestions < StandardError; end
  class InvalidAnswer < StandardError; end
  class AlreadyCompleted < StandardError; end

  belongs_to :question_source
  belongs_to :driving_category
  belongs_to :user
  enum :mode, { exam: "exam", learning: "learning" }, default: "exam", validate: true
  has_many :exam_questions, -> { order(:position) }, dependent: :destroy

  scope :in_progress, -> { where(completed_at: nil) }
  validates :started_at, presence: true
  validates :expires_at, absence: true, if: :learning?

  def self.start!(source:, category:, user:, timed: true, mode: "exam")
    raise NotEnoughQuestions, "Спочатку імпортуй базу питань." unless source

    transaction do
      ids = source.questions.for_category(category.code).reorder(Arel.sql("RANDOM()")).limit(QUESTION_COUNT).pluck(:id)
      unless ids.size == QUESTION_COUNT
        raise NotEnoughQuestions, "Для цієї категорії потрібно щонайменше #{QUESTION_COUNT} питань."
      end
      started_at = Time.current
      create!(question_source: source, driving_category: category, user: user, mode: mode, started_at: started_at,
        expires_at: timed && mode.to_s == "exam" ? started_at + TIME_LIMIT : nil).tap do |exam|
        ids.each_with_index { |id, index| exam.exam_questions.create!(question_id: id, position: index + 1) }
      end
    end
  end

  def completed?
    completed_at.present?
  end

  def answer!(exam_question_id:, answer_option_id:)
    # Serializes simultaneous submissions, including the final answer and stale tabs.
    with_lock do
      raise AlreadyCompleted if completed?
      submitted_at = Time.current
      if expired?(at: submitted_at)
        update!(completed_at: expires_at)
        nil
      elsif finish_from_answers!(at: submitted_at)
        nil
      else
        item = exam_questions.find(exam_question_id)
        # Revealing the solution makes this answer final; retries are idempotent.
        unless item.answered?
          option = item.question.answer_options.find_by(id: answer_option_id)
          raise InvalidAnswer, "Обери один із варіантів відповіді." unless option
          item.update!(answer_option: option, correct: option.correct?, answered_at: submitted_at)
        end
        # Recheck persisted answers even for an idempotent retry. A completed
        # attempt must never redirect to another answerable question.
        finish_from_answers!(at: submitted_at)
        item
      end
    end
  end

  def expire_if_due!
    return false unless expired?
    with_lock do
      if expired?
        update!(completed_at: expires_at)
        true
      else
        false
      end
    end
  end

  def finish_if_failed!
    return false if completed?
    with_lock do
      finish_from_answers!(at: Time.current)
    end
  end

  def next_unanswered_position(after: 0)
    remaining = exam_questions.where(answer_option_id: nil)
    remaining.where("position > ?", after).first&.position || remaining.first&.position || 1
  end

  private

  # Called only while holding the exam lock. Read the saved answers rather
  # than a possibly preloaded association or a count supplied by the browser.
  def finish_from_answers!(at:)
    return false if completed?

    counts = ExamQuestion.where(exam_id: id).where.not(answer_option_id: nil).group(:correct).count
    if counts.values.sum >= QUESTION_COUNT || (exam? && counts.fetch(false, 0) >= ERROR_LIMIT)
      update!(completed_at: at)
      true
    else
      false
    end
  end
end
