class AddTimerToExams < ActiveRecord::Migration[8.1]
  def change
    add_column :exams, :expires_at, :datetime
    add_check_constraint :exams, "expires_at IS NULL OR expires_at > started_at", name: "exams_valid_deadline"
  end
end
