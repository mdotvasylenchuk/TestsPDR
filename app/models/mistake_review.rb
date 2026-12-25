class MistakeReview < ApplicationRecord
  REQUIRED_POINTS = 3

  belongs_to :user
  belongs_to :question
  scope :pending, -> { where(points: 0...REQUIRED_POINTS) }

  def self.record_answer!(user_id:, question_id:, correct:, review: false)
    return unless user_id

    attributes = { user_id: user_id, question_id: question_id }
    if !correct
      upsert(attributes.merge(points: 0), unique_by: [:user_id, :question_id])
      0
    elsif review
      entry = find_by(attributes)
      return unless entry

      entry.with_lock do
        entry.update!(points: entry.points + 1) if entry.points < REQUIRED_POINTS
        entry.points
      end
    end
  end

  def self.import_history!(user)
    question_ids = QuestionStatistics.new(user: user, mistakes_only: true).scope.pluck(:id)
    insert_all(question_ids.map { |id| { user_id: user.id, question_id: id, points: 0 } },
      unique_by: [:user_id, :question_id]) if question_ids.any?
  end
end
