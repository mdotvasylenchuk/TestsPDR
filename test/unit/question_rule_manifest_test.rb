ENV["RAILS_ENV"] ||= "test"
require_relative "../../config/environment"
require "minitest/autorun"

class QuestionRuleManifestTest < Minitest::Test
  def test_bundled_associations_cover_the_exact_edition_and_each_question_text
    counts = Pdr::RuleReferences.new.validate!
    assert_equal Pdr::Dataset.new.questions.size, counts.values.sum
  end

  def test_every_published_link_has_recorded_page_or_official_anchor_evidence
    report = Rails.root.join("docs/reports/question-rule-references-2026-11-29")
    checks = JSON.parse(report.join("url-check.json").read).fetch("results")
    verified_pages = checks.select { |row| row["status"] == 200 && row["selected_route_matches"] }.map { |row| row.fetch("url") }
    anchors = JSON.parse(report.join("rada-provenance.json").read).fetch("verified_anchors")
    manifest = JSON.parse(Pdr::RuleReferences::MANIFEST_PATH.read)
    manifest.fetch("rules").each do |key, rule|
      url = rule.fetch("url")
      if url.start_with?("https://zakon.rada.gov.ua/")
        assert anchors.key?(url.split("#").last), "Unverified official anchor: #{key}"
      else
        assert_includes verified_pages, url, "Unverified selected Greenway page: #{key}"
      end
    end
  end
end
