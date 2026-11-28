class CreateExams < ActiveRecord::Migration[8.1]
  def change
    create_table :exams do |t|
      t.references :question_source, null: false, foreign_key: true
      t.references :driving_category, null: false, foreign_key: true
      t.datetime :started_at, null: false
      t.datetime :completed_at
      t.timestamps
    end
    add_check_constraint :exams, "completed_at IS NULL OR completed_at >= started_at", name: "exams_valid_completion_time"

    create_table :exam_questions do |t|
      t.references :exam, null: false, foreign_key: true
      t.references :question, null: false, foreign_key: true
      t.integer :position, null: false
      t.references :answer_option
      t.boolean :correct
      t.datetime :answered_at
      t.timestamps
    end
    add_index :exam_questions, [:exam_id, :position], unique: true
    add_index :exam_questions, [:exam_id, :question_id], unique: true
    add_check_constraint :exam_questions, "position BETWEEN 1 AND 20", name: "exam_questions_valid_position"
    add_check_constraint :exam_questions,
      "(answer_option_id IS NULL AND correct IS NULL AND answered_at IS NULL) OR " \
      "(answer_option_id IS NOT NULL AND correct IS NOT NULL AND answered_at IS NOT NULL)",
      name: "exam_questions_complete_answer"

    # A selected option must belong to this exact question, even for direct SQL writes.
    add_index :answer_options, [:id, :question_id], unique: true, name: "index_answer_options_for_exam_answers"
    add_foreign_key :exam_questions, :answer_options,
      column: [:answer_option_id, :question_id], primary_key: [:id, :question_id],
      name: "exam_questions_option_belongs_to_question"
  end
end
