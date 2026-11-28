class ExamQuestion < ApplicationRecord
  belongs_to :exam
  belongs_to :question
  belongs_to :answer_option, optional: true
  validates :position, numericality: { only_integer: true, in: 1..Exam::QUESTION_COUNT }, uniqueness: { scope: :exam_id }
  validates :question_id, uniqueness: { scope: :exam_id }
  validate :answer_option_belongs_to_question

  def answered?
    answer_option_id.present?
  end

  private

  def answer_option_belongs_to_question
    if answer_option && answer_option.question_id != question_id
      errors.add(:answer_option, "не належить цьому питанню")
    end
  end
end
