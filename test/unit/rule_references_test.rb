ENV["RAILS_ENV"] ||= "test"
require_relative "../../config/environment"
require "minitest/autorun"

class RuleReferencesTest < Minitest::Test
  Source = Struct.new(:repository_url, :revision, :dataset_sha256)
  QuestionRow = Struct.new(:source_key, :body, :question_source)

  def setup
    @source = Source.new("https://github.com/punjet/PDRAnkiDeck", "revision", "checksum")
    @question = QuestionRow.new("23-1", "Який спосіб буксирування?", @source)
    @manifest = {
      "source" => { "repository" => @source.repository_url, "revision" => "revision", "dataset_sha256" => "checksum" },
      "rules" => {
        "23:2_b" => { "label" => "ПДР 23.2 б)", "url" => "https://green-way.com.ua/uk/dovidniki/pdr-slider/rozdil-23/punkt-2_b" },
        "23:3" => { "label" => "ПДР 23.3", "url" => "https://green-way.com.ua/uk/dovidniki/pdr-slider/rozdil-23/punkt-3" }
      },
      "questions" => { "23-1" => { "body_sha256" => Digest::SHA256.hexdigest(@question.body),
        "status" => "mapped", "refs" => ["23:2_b", "23:3"], "rationale" => "Спосіб буксирування та умови його застосування.", "reason" => nil } }
    }
  end

  def test_returns_multiple_specific_points_in_order
    result = lookup
    assert_equal ["ПДР 23.2 б)", "ПДР 23.3"], result.fetch("rules").map { |rule| rule.fetch("label") }
    assert_equal "mapped", result.fetch("status")
  end

  def test_never_attaches_references_to_another_source_or_edited_question
    [:repository_url, :revision, :dataset_sha256].each do |field|
      original = @source[field]
      @source[field] = "different"
      assert_nil lookup
      @source[field] = original
    end
    @question.body += " змінено"
    assert_nil lookup
  end

  def test_unknown_question_is_not_assigned_a_chapter_fallback
    @question.source_key = "23-999"
    assert_nil lookup
  end

  def test_accepts_an_exact_official_PDR_anchor_as_an_alternative_source
    @manifest["rules"]["23:3"]["url"] = "https://zakon.rada.gov.ua/laws/show/1306-2001-%D0%BF#n440"
    assert_equal 2, lookup.fetch("rules").size
    @manifest["rules"]["23:3"]["url"] = "https://zakon.rada.gov.ua/laws/show/other-law#n440"
    assert_raises(Pdr::RuleReferences::Invalid) { lookup }
  end

  def test_outside_pdr_preserves_reason_without_fabricated_links
    @manifest["questions"]["23-1"].merge!("status" => "outside_pdr", "refs" => [], "reason" => "Питання стосується першої допомоги.")
    result = lookup
    assert_empty result.fetch("rules")
    assert_match /першої допомоги/, result.fetch("reason")
  end

  def test_rejects_untrusted_or_missing_rule_urls
    ["javascript:alert(1)", "https://evil.test/uk/dovidniki/pdr-slider/rozdil-23/punkt-3", "https://green-way.com.ua@evil.test/x"].each do |url|
      @manifest["rules"]["23:3"]["url"] = url
      assert_raises(Pdr::RuleReferences::Invalid) { lookup }
    end
    @manifest["rules"].delete("23:3")
    assert_raises(Pdr::RuleReferences::Invalid) { lookup }
  end

  def test_audit_detects_missing_questions_and_unsupported_statuses
    dataset = Struct.new(:manifest, :checksum, :questions).new(
      { "repository" => @source.repository_url, "revision" => "revision" }, "checksum",
      [{ "id" => "23-1", "text" => @question.body }])
    service = Pdr::RuleReferences.new(manifest: @manifest)
    assert_equal({ "mapped" => 1 }, service.validate!(dataset: dataset))
    @manifest["questions"]["23-1"]["status"] = "unverified"
    assert_raises(Pdr::RuleReferences::Invalid) { service.validate!(dataset: dataset) }
    @manifest["questions"].clear
    assert_raises(Pdr::RuleReferences::Invalid) { service.validate!(dataset: dataset) }
  end

  private

  def lookup
    Pdr::RuleReferences.new(manifest: @manifest).for(@question)
  end
end
