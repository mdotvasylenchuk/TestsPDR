ENV["RAILS_ENV"] ||= "test"
require_relative "../../config/environment"
require "minitest/autorun"

class QuestionGuidanceManifestTest < Minitest::Test
  def test_each_question_without_a_direct_PDR_link_has_a_reviewed_guidance_outcome
    rules = JSON.parse(Pdr::RuleReferences::MANIFEST_PATH.read)
    expected = rules.fetch("questions").values.count { |entry| entry.fetch("status") != "mapped" }
    result = Pdr::QuestionGuidance.new.validate!
    assert_equal expected, result.values.sum
  end

  def test_supported_and_contextual_explanations_have_sources_but_unresolved_outcomes_do_not_invent_them
    manifest = JSON.parse(Pdr::QuestionGuidance::MANIFEST_PATH.read)
    entries = manifest.fetch("entries")
    assert_equal "supported", entries.fetch("37-1").fetch("coverage")
    assert_equal "context_only", entries.fetch("37-22").fetch("coverage")
    assert entries.fetch("37-22").fetch("warning").present?
    entries.each do |id, entry|
      if entry.fetch("coverage") == "unresolved"
        assert_empty entry.fetch("source_keys"), id
      else
        assert entry.fetch("source_keys").any?, id
      end
    end
  end
end
