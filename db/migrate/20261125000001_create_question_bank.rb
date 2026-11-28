class CreateQuestionBank < ActiveRecord::Migration[8.1]
  def change
    create_table :question_sources do |t|
      t.string :name, null: false
      t.string :repository_url, null: false
      t.string :revision, null: false
      t.string :official_reference, null: false
      t.string :license, null: false
      t.string :dataset_sha256, null: false
      t.datetime :imported_at
      t.timestamps
    end
    add_index :question_sources, [:repository_url, :revision], unique: true

    create_table :sections do |t|
      t.references :question_source, null: false, foreign_key: true
      t.string :code, null: false
      t.string :name, null: false
      t.integer :position, null: false
      t.timestamps
    end
    add_index :sections, [:question_source_id, :code], unique: true
    add_check_constraint :sections, "position > 0", name: "sections_positive_position"

    create_table :driving_categories do |t|
      t.string :code, null: false
      t.timestamps
    end
    add_index :driving_categories, :code, unique: true

    create_table :category_sections do |t|
      t.references :driving_category, null: false, foreign_key: true
      t.references :section, null: false, foreign_key: true
    end
    add_index :category_sections, [:driving_category_id, :section_id], unique: true

    create_table :questions do |t|
      t.references :section, null: false, foreign_key: true
      t.string :source_key, null: false
      t.integer :number, null: false
      t.text :body, null: false
      t.integer :source_page, null: false
      t.string :verification_status, null: false
      t.boolean :needs_review, default: false, null: false
      t.jsonb :source_payload, default: {}, null: false
      t.timestamps
    end
    add_index :questions, [:section_id, :number], unique: true
    add_index :questions, [:section_id, :source_key], unique: true
    add_index :questions, :needs_review
    add_check_constraint :questions, "number > 0 AND source_page > 0", name: "questions_positive_numbers"

    create_table :answer_options do |t|
      t.references :question, null: false, foreign_key: true
      t.integer :position, null: false
      t.text :body, null: false
      t.boolean :correct, null: false, default: false
      t.timestamps
    end
    add_index :answer_options, [:question_id, :position], unique: true
    add_index :answer_options, :question_id, unique: true, where: "correct", name: "one_correct_option_per_question"
    add_check_constraint :answer_options, "position BETWEEN 1 AND 9", name: "options_valid_position"

    create_table :question_images do |t|
      t.references :question, null: false, foreign_key: true
      t.integer :position, null: false
      t.string :source_path, null: false
      t.string :sha256, null: false
      t.timestamps
    end
    add_index :question_images, [:question_id, :position], unique: true
    add_check_constraint :question_images, "position > 0", name: "images_positive_position"

    create_table :answer_attempts do |t|
      t.references :answer_option, null: false, foreign_key: true
      t.boolean :correct, null: false
      t.timestamps
    end
  end
end
