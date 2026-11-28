class QuestionImage < ApplicationRecord
  belongs_to :question
  validates :source_path, :sha256, presence: true
  validates :position, numericality: { only_integer: true, greater_than: 0 }, uniqueness: { scope: :question_id }
end
