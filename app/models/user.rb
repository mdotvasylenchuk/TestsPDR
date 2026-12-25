class User < ApplicationRecord
  has_secure_password reset_token: false
  has_many :sessions, dependent: :destroy
  has_many :exams, dependent: :destroy
  has_many :answer_attempts, dependent: :destroy
  has_many :mistake_reviews, dependent: :destroy

  normalizes :login, with: ->(value) { value.strip.downcase }
  validates :study_category, inclusion: { in: Pdr::Dataset::CATEGORIES }
  validates :login, presence: true, length: { maximum: 40 },
    format: { with: /\A[[:alnum:]_.-]+\z/u, message: "може містити літери, цифри, крапку, дефіс і підкреслення" },
    uniqueness: { case_sensitive: false }
end
