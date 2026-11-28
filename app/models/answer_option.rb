class AnswerOption < ApplicationRecord
  belongs_to :question
  has_many :answer_attempts, dependent: :restrict_with_exception
  has_many :exam_questions, dependent: :restrict_with_exception
  validates :body, presence: true
  validates :position, numericality: { only_integer: true, in: 1..9 }, uniqueness: { scope: :question_id }
  validates :correct, inclusion: { in: [true, false] }
end
