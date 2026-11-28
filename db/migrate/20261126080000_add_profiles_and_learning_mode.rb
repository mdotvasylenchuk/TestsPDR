class AddProfilesAndLearningMode < ActiveRecord::Migration[8.1]
  def change
    # Existing anonymous history is retained until the first profile claims it.
    add_reference :exams, :user, foreign_key: true
    add_reference :answer_attempts, :user, foreign_key: true
    add_column :exams, :mode, :string, null: false, default: "exam"
    add_check_constraint :exams, "mode IN ('exam', 'learning')", name: "exams_valid_mode"
    add_check_constraint :exams, "mode <> 'learning' OR expires_at IS NULL", name: "learning_without_deadline"
  end
end
