class QuestionSource < ApplicationRecord
  has_many :sections, dependent: :restrict_with_exception
  has_many :questions, through: :sections
  has_many :exams, dependent: :restrict_with_exception
  validates :name, :repository_url, :revision, :official_reference, :license, :dataset_sha256, presence: true
  validates :revision, uniqueness: { scope: :repository_url }
end
