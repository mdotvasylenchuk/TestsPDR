class CategorySection < ApplicationRecord
  belongs_to :driving_category
  belongs_to :section
  validates :section_id, uniqueness: { scope: :driving_category_id }
end
