class Question < ApplicationRecord
  belongs_to :section
  has_one :question_source, through: :section
  has_many :answer_options, -> { order(:position) }, dependent: :restrict_with_exception
  has_many :question_images, -> { order(:position) }, dependent: :destroy
  has_many :answer_attempts, through: :answer_options
  has_many :exam_questions, dependent: :restrict_with_exception
  scope :ordered, -> { order(:number) }
  scope :for_category, ->(code) { joins(section: :driving_categories).where(driving_categories: { code: code }) }
  validates :source_key, :body, :verification_status, presence: true
  validates :number, :source_page, numericality: { only_integer: true, greater_than: 0 }
  validates :number, uniqueness: { scope: :section_id }

  def correct_option
    answer_options.detect(&:correct?)
  end

  def rule_references
    Pdr::RuleReferences.for(self)
  end

  def guidance
    Pdr::QuestionGuidance.for(self)
  end
end
