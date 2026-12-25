class ExamQuestion < ApplicationRecord
  belongs_to :exam
  belongs_to :question
  belongs_to :answer_option, optional: true
  validates :position, numericality: { only_integer: true, in: 1..Exam::QUESTION_COUNT }, uniqueness: { scope: :exam_id }
  validates :question_id, uniqueness: { scope: :exam_id }
  validate :answer_option_belongs_to_question
  before_save :record_mistake, if: :new_answer?

  def answered?
    answer_option_id.present?
  end

  private

  def new_answer?
    answered? && will_save_change_to_answer_option_id? && answer_option_id_in_database.nil?
  end

  def record_mistake
    points = MistakeReview.record_answer!(user_id: exam.user_id, question_id: question_id, correct: correct, review: exam.mistakes?)
    self.mistake_points = points if exam.mistakes?
  end

  def answer_option_belongs_to_question
    if answer_option && answer_option.question_id != question_id
      errors.add(:answer_option, "не належить цьому питанню")
    end
  end
end
