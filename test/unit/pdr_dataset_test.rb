require "minitest/autorun"
require "tmpdir"
require "fileutils"
require_relative "../../lib/pdr/dataset"

class PdrDatasetTest < Minitest::Test
  def test_bundled_dataset_is_complete_and_integral
    dataset = Pdr::Dataset.new.validate!
    assert_equal 2332, dataset.report[:questions]
    assert_equal 7512, dataset.report[:answer_options]
    assert_equal 1168, dataset.report[:images]
    assert_equal 1762, dataset.report[:category_b]
    assert_equal 2, dataset.report[:needs_review]
    question = dataset.questions.find { |row| row["id"] == "62-6" }
    assert_equal 4, question.fetch("correctNumber")
    assert_equal 3, question.fetch("correctIndex")
    assert_equal "official-pdf", question.fetch("verified")
    assert_equal "official-review", dataset.questions.find { |row| row["id"] == "53-39" }.fetch("verified")
  end

  def test_out_of_range_answer_is_rejected
    dataset = Pdr::Dataset.new
    dataset.questions.first["correctNumber"] = 99
    assert_raises(Pdr::Dataset::Invalid) { dataset.validate! }
  end

  def test_zero_based_and_one_based_answers_must_agree
    dataset = Pdr::Dataset.new
    dataset.questions.first["correctIndex"] = 0
    assert_raises(Pdr::Dataset::Invalid) { dataset.validate! }
  end

  def test_duplicate_question_is_rejected
    dataset = Pdr::Dataset.new
    dataset.questions << dataset.questions.first.dup
    assert_raises(Pdr::Dataset::Invalid) { dataset.validate! }
  end

  def test_missing_numbers_are_rejected
    dataset = Pdr::Dataset.new
    dataset.questions.shift
    assert_raises(Pdr::Dataset::Invalid) { dataset.validate! }
  end

  def test_path_traversal_is_rejected
    dataset = Pdr::Dataset.new
    dataset.questions.first["images"] = ["../../Gemfile"]
    assert_raises(Pdr::Dataset::Invalid) { dataset.validate! }
  end

  def test_category_mapping_keeps_specialized_questions_separate
    dataset = Pdr::Dataset.new
    assert_includes dataset.categories_for("8.1"), "B"
    assert_equal %w[B1 B], dataset.categories_for("44")
    refute_includes dataset.categories_for("48"), "B"
    assert_equal %w[T], dataset.categories_for("63")
    assert_raises(Pdr::Dataset::Invalid) { dataset.categories_for("64") }
  end

  def test_changed_image_is_rejected_by_checksum
    Dir.mktmpdir do |dir|
      root = Pathname.new(dir)
      FileUtils.mkdir_p(root.join("data/images"))
      image = root.join("data/images/test.png")
      image.write("original")
      question = { "id" => "1-1", "section" => "1", "number" => 1, "text" => "Питання?",
        "options" => ["Так", "Ні"], "correctNumber" => 1, "correctIndex" => 0,
        "verified" => "manual", "page" => 1, "images" => ["images/test.png"] }
      root.join("data/questions.json").write(JSON.generate(sections: [{ id: "1", name: "Тема" }], questions: [question]))
      root.join("manifest.json").write("{}")
      paths = %w[data/questions.json manifest.json data/images/test.png]
      root.join("checksums.json").write(JSON.generate(paths.map { |path| { path: path, sha256: Digest::SHA256.file(root.join(path)).hexdigest } }))
      Pdr::Dataset.new(root: root).validate!
      image.write("changed")
      assert_raises(Pdr::Dataset::Invalid) { Pdr::Dataset.new(root: root).validate! }
    end
  end
end
