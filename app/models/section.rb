class Section < ApplicationRecord
  belongs_to :question_source
  has_many :questions, dependent: :restrict_with_exception
  has_many :category_sections, dependent: :destroy
  has_many :driving_categories, through: :category_sections
  scope :ordered, -> { order(:position) }
  validates :code, :name, presence: true
  validates :code, uniqueness: { scope: :question_source_id }
  validates :position, numericality: { only_integer: true, greater_than: 0 }
end
