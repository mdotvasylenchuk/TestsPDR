ENV["RAILS_ENV"] ||= "test"
require_relative "../../config/environment"
require "minitest/autorun"

class QuestionGuidanceTest < Minitest::Test
  Source = Struct.new(:repository_url, :revision, :dataset_sha256)
  QuestionRow = Struct.new(:source_key, :body, :question_source)

  def setup
    @source = Source.new("https://github.com/punjet/PDRAnkiDeck", "revision", "checksum")
    @question = QuestionRow.new("37-1", "Що робити при травмі?", @source)
    @entry = { "body_sha256" => Digest::SHA256.hexdigest(@question.body), "explanation" => "Довідка пояснює допомогу при травмі.",
      "source_keys" => ["medical"], "warning" => nil, "coverage" => "supported" }
    @manifest = { "source" => { "repository" => @source.repository_url, "revision" => "revision", "dataset_sha256" => "checksum" },
      "sources" => { "medical" => { "title" => "Порядок МОЗ", "publisher" => "МОЗ України", "language" => "uk",
        "checked_on" => "2026-11-29", "url" => "https://zakon.rada.gov.ua/laws/show/z0356-22#Text" } },
      "entries" => { "37-1" => @entry } }
    @dataset = Struct.new(:manifest, :checksum, :questions).new(
      { "repository" => @source.repository_url, "revision" => "revision" }, "checksum", [{ "id" => "37-1", "text" => @question.body }])
  end

  def test_resolves_sources_with_explanation_and_preserves_conflict_warning
    @entry.merge!("coverage" => "context_only", "warning" => "Старий ключ не підтверджений цим джерелом.")
    result = service.for(@question)
    assert_equal "МОЗ України", result.fetch("sources").first.fetch("publisher")
    assert_equal @entry.fetch("warning"), result.fetch("warning")
    assert_equal "context_only", result.fetch("coverage")
  end

  def test_source_revision_checksum_and_question_text_must_match
    [:repository_url, :revision, :dataset_sha256].each do |field|
      original = @source[field]
      @source[field] = "another"
      assert_nil service.for(@question)
      @source[field] = original
    end
    @question.body += " змінено"
    assert_nil service.for(@question)
  end

  def test_never_invents_a_reference_for_unknown_or_unresolved_questions
    @question.source_key = "37-999"
    assert_nil service.for(@question)
    @question.source_key = "37-1"
    @entry.merge!("coverage" => "unresolved", "source_keys" => [])
    assert_empty service.for(@question).fetch("sources")
  end

  def test_rejects_unsafe_urls_and_missing_catalog_entries
    ["javascript:alert(1)", "http://example.com/guide", "https://user:password@example.com/guide"].each do |url|
      @manifest["sources"]["medical"]["url"] = url
      assert_raises(Pdr::QuestionGuidance::Invalid) { service.for(@question) }
    end
    @manifest["sources"].clear
    assert_raises(Pdr::QuestionGuidance::Invalid) { service.for(@question) }
  end

  def test_audit_detects_gaps_wrong_classifications_and_stale_text
    assert_equal({ "supported" => 1 }, service.validate!(dataset: @dataset, expected_ids: ["37-1"]))
    assert_raises(Pdr::QuestionGuidance::Invalid) { service.validate!(dataset: @dataset, expected_ids: ["37-1", "37-2"]) }
    @entry["source_keys"] = []
    assert_raises(Pdr::QuestionGuidance::Invalid) { service.validate!(dataset: @dataset, expected_ids: ["37-1"]) }
    @entry.merge!("source_keys" => ["medical"], "body_sha256" => "stale")
    assert_raises(Pdr::QuestionGuidance::Invalid) { service.validate!(dataset: @dataset, expected_ids: ["37-1"]) }
  end

  private

  def service
    Pdr::QuestionGuidance.new(manifest: @manifest)
  end
end
