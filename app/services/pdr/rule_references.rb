module Pdr
  class RuleReferences
    class Invalid < StandardError; end

    MANIFEST_PATH = Rails.root.join("data/question_rule_references.json")
    RULE_URL = %r{\Ahttps://green-way\.com\.ua/uk/dovidniki/pdr-slider/rozdil-\d+/punkt-[a-z0-9_-]+\z}
    OFFICIAL_URL = %r{\Ahttps://zakon\.rada\.gov\.ua/laws/show/1306-2001-%D0%BF\#n\d+\z}

    def self.for(question)
      @catalog ||= new
      @catalog.for(question)
    end

    def initialize(manifest: nil)
      @manifest = manifest || JSON.parse(MANIFEST_PATH.read)
    end

    # Offline integrity check for maintainers; request-time lookups only inspect one entry.
    def validate!(dataset: Dataset.new)
      expected = @manifest.fetch("source")
      unless expected.fetch("repository") == dataset.manifest.fetch("repository") &&
        expected.fetch("revision") == dataset.manifest.fetch("revision") && expected.fetch("dataset_sha256") == dataset.checksum
        raise Invalid, "Прив’язки призначені для іншої редакції бази"
      end
      entries = @manifest.fetch("questions")
      unless entries.keys.sort == dataset.questions.map { |row| row.fetch("id") }.sort
        raise Invalid, "Пропущені або зайві питання у прив’язках"
      end
      @manifest.fetch("rules").each do |key, rule|
        section, slug = key.split(":", 2)
        valid_route = if section == "rada"
          OFFICIAL_URL.match?(rule.fetch("url"))
        else
          RULE_URL.match?(rule.fetch("url")) && rule.fetch("url").end_with?("/rozdil-#{section}/punkt-#{slug}")
        end
        unless rule.fetch("label").present? && valid_route
          raise Invalid, "Некоректна адреса або назва правила: #{key}"
        end
      end
      dataset.questions.each do |row|
        entry = entries.fetch(row.fetch("id"))
        status = entry.fetch("status")
        refs = entry.fetch("refs")
        unless %w[mapped outside_pdr needs_review].include?(status) && refs.is_a?(Array) && refs.uniq == refs &&
          refs.all? { |key| @manifest.fetch("rules").key?(key) } &&
          (status == "mapped" ? refs.any? && entry.fetch("rationale").present? : refs.empty? && entry.fetch("reason").present?) &&
          entry.fetch("body_sha256") == Digest::SHA256.hexdigest(row.fetch("text").squish)
          raise Invalid, "Некоректна прив’язка питання #{row.fetch('id')}"
        end
      end
      entries.values.group_by { |entry| entry.fetch("status") }.transform_values(&:size)
    rescue KeyError, TypeError => error
      raise Invalid, "Некоректна структура прив’язок: #{error.message}"
    end

    def for(question)
      source = question.question_source
      expected = @manifest.fetch("source")
      return unless source && source.repository_url == expected.fetch("repository") &&
        source.revision == expected.fetch("revision") && source.dataset_sha256 == expected.fetch("dataset_sha256")

      entry = @manifest.fetch("questions")[question.source_key]
      return unless entry && entry.fetch("body_sha256") == Digest::SHA256.hexdigest(question.body)

      rules = entry.fetch("refs").map do |key|
        rule = @manifest.fetch("rules")[key]
        raise Invalid, "Невідоме або недозволене посилання ПДР: #{key}" unless rule &&
          (RULE_URL.match?(rule.fetch("url")) || OFFICIAL_URL.match?(rule.fetch("url")))
        rule
      end
      entry.merge("rules" => rules)
    end
  end
end
