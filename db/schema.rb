# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_25_000000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "answer_attempts", force: :cascade do |t|
    t.bigint "answer_option_id", null: false
    t.boolean "correct", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id"
    t.index ["answer_option_id"], name: "index_answer_attempts_on_answer_option_id"
    t.index ["user_id"], name: "index_answer_attempts_on_user_id"
  end

  create_table "answer_options", force: :cascade do |t|
    t.bigint "question_id", null: false
    t.integer "position", null: false
    t.text "body", null: false
    t.boolean "correct", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["id", "question_id"], name: "index_answer_options_for_exam_answers", unique: true
    t.index ["question_id", "position"], name: "index_answer_options_on_question_id_and_position", unique: true
    t.index ["question_id"], name: "index_answer_options_on_question_id"
    t.index ["question_id"], name: "one_correct_option_per_question", unique: true, where: "correct"
    t.check_constraint "\"position\" >= 1 AND \"position\" <= 9", name: "options_valid_position"
  end

  create_table "category_sections", force: :cascade do |t|
    t.bigint "driving_category_id", null: false
    t.bigint "section_id", null: false
    t.index ["driving_category_id", "section_id"], name: "index_category_sections_on_driving_category_id_and_section_id", unique: true
    t.index ["driving_category_id"], name: "index_category_sections_on_driving_category_id"
    t.index ["section_id"], name: "index_category_sections_on_section_id"
  end

  create_table "driving_categories", force: :cascade do |t|
    t.string "code", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_driving_categories_on_code", unique: true
  end

  create_table "exam_questions", force: :cascade do |t|
    t.bigint "exam_id", null: false
    t.bigint "question_id", null: false
    t.integer "position", null: false
    t.bigint "answer_option_id"
    t.boolean "correct"
    t.datetime "answered_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "mistake_points"
    t.index ["answer_option_id"], name: "index_exam_questions_on_answer_option_id"
    t.index ["exam_id", "position"], name: "index_exam_questions_on_exam_id_and_position", unique: true
    t.index ["exam_id", "question_id"], name: "index_exam_questions_on_exam_id_and_question_id", unique: true
    t.index ["exam_id"], name: "index_exam_questions_on_exam_id"
    t.index ["question_id"], name: "index_exam_questions_on_question_id"
    t.check_constraint "\"position\" >= 1 AND \"position\" <= 20", name: "exam_questions_valid_position"
    t.check_constraint "answer_option_id IS NULL AND correct IS NULL AND answered_at IS NULL OR answer_option_id IS NOT NULL AND correct IS NOT NULL AND answered_at IS NOT NULL", name: "exam_questions_complete_answer"
    t.check_constraint "mistake_points >= 0 AND mistake_points <= 3", name: "exam_questions_valid_mistake_points"
  end

  create_table "exams", force: :cascade do |t|
    t.bigint "question_source_id", null: false
    t.bigint "driving_category_id", null: false
    t.datetime "started_at", null: false
    t.datetime "completed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "expires_at"
    t.bigint "user_id"
    t.string "mode", default: "exam", null: false
    t.index ["driving_category_id"], name: "index_exams_on_driving_category_id"
    t.index ["question_source_id"], name: "index_exams_on_question_source_id"
    t.index ["user_id"], name: "index_exams_on_user_id"
    t.check_constraint "completed_at IS NULL OR completed_at >= started_at", name: "exams_valid_completion_time"
    t.check_constraint "expires_at IS NULL OR expires_at > started_at", name: "exams_valid_deadline"
    t.check_constraint "mode::text = 'exam'::text OR expires_at IS NULL", name: "practice_without_deadline"
    t.check_constraint "mode::text = ANY (ARRAY['exam'::character varying, 'learning'::character varying, 'mistakes'::character varying]::text[])", name: "exams_valid_mode"
  end

  create_table "mistake_reviews", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "question_id", null: false
    t.integer "points", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["question_id"], name: "index_mistake_reviews_on_question_id"
    t.index ["user_id", "question_id"], name: "index_mistake_reviews_on_user_id_and_question_id", unique: true
    t.index ["user_id"], name: "index_mistake_reviews_on_user_id"
    t.check_constraint "points >= 0 AND points <= 3", name: "mistake_reviews_valid_points"
  end

  create_table "question_images", force: :cascade do |t|
    t.bigint "question_id", null: false
    t.integer "position", null: false
    t.string "source_path", null: false
    t.string "sha256", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["question_id", "position"], name: "index_question_images_on_question_id_and_position", unique: true
    t.index ["question_id"], name: "index_question_images_on_question_id"
    t.check_constraint "\"position\" > 0", name: "images_positive_position"
  end

  create_table "question_sources", force: :cascade do |t|
    t.string "name", null: false
    t.string "repository_url", null: false
    t.string "revision", null: false
    t.string "official_reference", null: false
    t.string "license", null: false
    t.string "dataset_sha256", null: false
    t.datetime "imported_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["repository_url", "revision"], name: "index_question_sources_on_repository_url_and_revision", unique: true
  end

  create_table "questions", force: :cascade do |t|
    t.bigint "section_id", null: false
    t.string "source_key", null: false
    t.integer "number", null: false
    t.text "body", null: false
    t.integer "source_page", null: false
    t.string "verification_status", null: false
    t.boolean "needs_review", default: false, null: false
    t.jsonb "source_payload", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["needs_review"], name: "index_questions_on_needs_review"
    t.index ["section_id", "number"], name: "index_questions_on_section_id_and_number", unique: true
    t.index ["section_id", "source_key"], name: "index_questions_on_section_id_and_source_key", unique: true
    t.index ["section_id"], name: "index_questions_on_section_id"
    t.check_constraint "number > 0 AND source_page > 0", name: "questions_positive_numbers"
  end

  create_table "sections", force: :cascade do |t|
    t.bigint "question_source_id", null: false
    t.string "code", null: false
    t.string "name", null: false
    t.integer "position", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["question_source_id", "code"], name: "index_sections_on_question_source_id_and_code", unique: true
    t.index ["question_source_id"], name: "index_sections_on_question_source_id"
    t.check_constraint "\"position\" > 0", name: "sections_positive_position"
  end

  create_table "sessions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "login", null: false
    t.string "password_digest", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "study_category", default: "B", null: false
    t.index "lower((login)::text)", name: "index_users_on_normalized_login", unique: true
  end

  add_foreign_key "answer_attempts", "answer_options"
  add_foreign_key "answer_attempts", "users"
  add_foreign_key "answer_options", "questions"
  add_foreign_key "category_sections", "driving_categories"
  add_foreign_key "category_sections", "sections"
  add_foreign_key "exam_questions", "answer_options", column: ["answer_option_id", "question_id"], primary_key: ["id", "question_id"], name: "exam_questions_option_belongs_to_question"
  add_foreign_key "exam_questions", "exams"
  add_foreign_key "exam_questions", "questions"
  add_foreign_key "exams", "driving_categories"
  add_foreign_key "exams", "question_sources"
  add_foreign_key "exams", "users"
  add_foreign_key "mistake_reviews", "questions"
  add_foreign_key "mistake_reviews", "users"
  add_foreign_key "question_images", "questions"
  add_foreign_key "questions", "sections"
  add_foreign_key "sections", "question_sources"
  add_foreign_key "sessions", "users"
end
