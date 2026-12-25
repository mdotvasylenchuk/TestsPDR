class AnswerAttempt < ApplicationRecord
  belongs_to :answer_option
  belongs_to :user
  has_one :question, through: :answer_option
  before_validation :snapshot_result, on: :create
  after_create :record_mistake
  validates :correct, inclusion: { in: [true, false] }

  private

  def record_mistake
    MistakeReview.record_answer!(user_id: user_id, question_id: answer_option.question_id, correct: correct)
  end

  def snapshot_result
    self.correct = answer_option.correct? if answer_option
  end
end
