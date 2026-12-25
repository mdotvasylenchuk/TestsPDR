class AddMistakeReview < ActiveRecord::Migration[8.1]
  def up
    remove_check_constraint :exams, name: "exams_valid_mode"
    remove_check_constraint :exams, name: "learning_without_deadline"
    add_check_constraint :exams, "mode IN ('exam', 'learning', 'mistakes')", name: "exams_valid_mode"
    add_check_constraint :exams, "mode = 'exam' OR expires_at IS NULL", name: "practice_without_deadline"

    create_table :mistake_reviews do |t|
      t.references :user, null: false, foreign_key: true
      t.references :question, null: false, foreign_key: true
      t.integer :points, default: 0, null: false
      t.timestamps
      t.index [:user_id, :question_id], unique: true
      t.check_constraint "points BETWEEN 0 AND 3", name: "mistake_reviews_valid_points"
    end
    add_column :exam_questions, :mistake_points, :integer
    add_check_constraint :exam_questions, "mistake_points BETWEEN 0 AND 3", name: "exam_questions_valid_mistake_points"

    execute <<~SQL
      INSERT INTO mistake_reviews (user_id, question_id, points, created_at, updated_at)
      SELECT user_id, question_id, 0, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP
      FROM (
        SELECT answer_attempts.user_id, answer_options.question_id
        FROM answer_attempts JOIN answer_options ON answer_options.id = answer_attempts.answer_option_id
        WHERE answer_attempts.correct = FALSE AND answer_attempts.user_id IS NOT NULL
        UNION
        SELECT exams.user_id, exam_questions.question_id
        FROM exam_questions JOIN exams ON exams.id = exam_questions.exam_id
        WHERE exam_questions.correct = FALSE AND exams.user_id IS NOT NULL
      ) AS historical_mistakes
    SQL
  end

  def down
    raise ActiveRecord::IrreversibleMigration, "Mistake review history would be lost"
  end
end
