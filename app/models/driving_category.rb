class DrivingCategory < ApplicationRecord
  has_many :category_sections, dependent: :destroy
  has_many :sections, through: :category_sections
  has_many :exams, dependent: :restrict_with_exception
  validates :code, presence: true, uniqueness: true
end
