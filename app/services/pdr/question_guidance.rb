require "uri"

module Pdr
  class QuestionGuidance
    class Invalid < StandardError; end
    MANIFEST_PATH = Rails.root.join("data/question_guidance.json")
    COVERAGE = %w[supported context_only unresolved].freeze

    def self.for(question)
      @catalog ||= new
      @catalog.for(question)
    end

    def initialize(manifest: nil)
      @manifest = manifest || JSON.parse(MANIFEST_PATH.read)
    end

    def for(question)
      source = question.question_source
      expected = @manifest.fetch("source")
      return unless source && source.repository_url == expected.fetch("repository") &&
        source.revision == expected.fetch("revision") && source.dataset_sha256 == expected.fetch("dataset_sha256")
      entry = @manifest.fetch("entries")[question.source_key]
      return unless entry && entry.fetch("body_sha256") == Digest::SHA256.hexdigest(question.body)
      entry.merge("sources" => entry.fetch("source_keys").map { |key| source_for(key) })
    end

    def validate!(dataset: Dataset.new, expected_ids: nil)
      expected = @manifest.fetch("source")
      unless expected.fetch("repository") == dataset.manifest.fetch("repository") &&
        expected.fetch("revision") == dataset.manifest.fetch("revision") && expected.fetch("dataset_sha256") == dataset.checksum
        raise Invalid, "Довідки призначені для іншої редакції бази"
      end
      expected_ids ||= JSON.parse(RuleReferences::MANIFEST_PATH.read).fetch("questions")
        .select { |_id, entry| entry.fetch("status") != "mapped" }.keys
      entries = @manifest.fetch("entries")
      raise Invalid, "Пропущені або зайві питання в довідках" unless entries.keys.sort == expected_ids.sort
      @manifest.fetch("sources").each_key { |key| source_for(key) }
      rows = dataset.questions.index_by { |row| row.fetch("id") }
      entries.each do |id, entry|
        row = rows[id]
        keys = entry.fetch("source_keys")
        coverage = entry.fetch("coverage")
        warning = entry.fetch("warning")
        unless row && COVERAGE.include?(coverage) && entry.fetch("explanation").is_a?(String) && entry.fetch("explanation").present? &&
          keys.is_a?(Array) && keys.uniq == keys && keys.all? { |key| @manifest.fetch("sources").key?(key) } &&
          (coverage == "unresolved" ? keys.empty? : (1..2).cover?(keys.size)) &&
          (warning.nil? || (warning.is_a?(String) && warning.present?)) &&
          entry.fetch("body_sha256") == Digest::SHA256.hexdigest(row.fetch("text").squish)
          raise Invalid, "Некоректна довідка питання #{id}"
        end
      end
      entries.values.group_by { |entry| entry.fetch("coverage") }.transform_values(&:size)
    rescue KeyError, TypeError => error
      raise Invalid, "Некоректна структура довідок: #{error.message}"
    end

    private

    def source_for(key)
      source = @manifest.fetch("sources")[key]
      raise Invalid, "Невідоме джерело довідки: #{key}" unless source
      uri = URI.parse(source.fetch("url"))
      unless uri.is_a?(URI::HTTPS) && uri.host.present? && uri.userinfo.nil? &&
        source.fetch("title").present? && source.fetch("publisher").present? &&
        %w[uk en de fr].include?(source.fetch("language")) && source.fetch("checked_on").match?(/\A\d{4}-\d{2}-\d{2}\z/)
        raise Invalid, "Некоректне джерело довідки: #{key}"
      end
      source
    rescue URI::InvalidURIError, KeyError
      raise Invalid, "Некоректна адреса або метадані джерела: #{key}"
    end
  end
end
