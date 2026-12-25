class Exam < ApplicationRecord
  include ExamTiming
  QUESTION_COUNT = 20
  LEARNING_HISTORY_LIMIT = 5
  ERROR_LIMIT = 3
  TIME_LIMIT = 20.minutes
  class NotEnoughQuestions < StandardError; end
  class InvalidAnswer < StandardError; end
  class AlreadyCompleted < StandardError; end

  belongs_to :question_source
  belongs_to :driving_category
  belongs_to :user
  enum :mode, { exam: "exam", learning: "learning", mistakes: "mistakes" }, default: "exam", validate: true
  has_many :exam_questions, -> { order(:position) }, dependent: :destroy

  scope :in_progress, -> { where(completed_at: nil) }
  validates :started_at, presence: true
  validates :expires_at, absence: true, unless: :exam?

  def self.start!(source:, category:, user:, timed: true, mode: "exam")
    raise NotEnoughQuestions, "Спочатку імпортуй базу питань." unless source

    transaction do
      questions = source.questions.for_category(category.code)
      # Serialize starts for a user to avoid overlapping exam or mistake review sessions.
      user.lock!("FOR NO KEY UPDATE")
      if mode.to_s == "mistakes"
        user.exams.mistakes.in_progress.find_each do |previous|
          previous.with_lock { previous.update!(completed_at: Time.current) unless previous.completed? }
        end
      end
      ids = if mode.to_s == "learning"
        learning_question_ids(questions, source: source, user: user)
      elsif mode.to_s == "mistakes"
        questions.where(id: user.mistake_reviews.pending.select(:question_id)).reorder(Arel.sql("RANDOM()")).limit(QUESTION_COUNT).pluck(:id)
      else
        questions.reorder(Arel.sql("RANDOM()")).limit(QUESTION_COUNT).pluck(:id)
      end
      if mode.to_s == "mistakes"
        raise NotEnoughQuestions, "Усі помилки виправлено!" if ids.empty?
      elsif ids.size != QUESTION_COUNT
        raise NotEnoughQuestions, "Для цієї категорії потрібно щонайменше #{QUESTION_COUNT} питань."
      end
      user.exams.exam.in_progress.find_each(&:abandon!) if mode.to_s == "exam"
      started_at = Time.current
      create!(question_source: source, driving_category: category, user: user, mode: mode, started_at: started_at,
        expires_at: timed && mode.to_s == "exam" ? started_at + TIME_LIMIT : nil).tap do |exam|
        exam.exam_questions.insert_all!(ids.map.with_index(1) { |id, position| { question_id: id, position: position } })
      end
    end
  end

  def self.learning_question_ids(questions, source:, user:)
    recent_sessions = user.exams.learning.where(question_source: source)
      .order(id: :desc).limit(LEARNING_HISTORY_LIMIT).select(:id)
    last_seen = ExamQuestion.where(exam_id: recent_sessions).group(:question_id)
      .select(:question_id, "MAX(exam_id) AS last_exam_id")

    # Prefer questions outside the recent sessions, then the least recently assigned.
    questions.joins("LEFT JOIN (#{last_seen.to_sql}) AS learning_history ON learning_history.question_id = questions.id")
      .reorder(Arel.sql("learning_history.last_exam_id ASC NULLS FIRST, RANDOM()"))
      .limit(QUESTION_COUNT).pluck(:id).shuffle
  end
  private_class_method :learning_question_ids

  def completed?
    completed_at.present?
  end

  def abandon!
    with_lock do
      destroy! unless completed?
    end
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
    if counts.values.sum >= (mistakes? ? exam_questions.size : QUESTION_COUNT) || (exam? && counts.fetch(false, 0) >= ERROR_LIMIT)
      update!(completed_at: at)
      true
    else
      false
    end
  end
end
