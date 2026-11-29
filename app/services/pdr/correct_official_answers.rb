module Pdr
  class CorrectOfficialAnswers
    class UnsafeCorrection < StandardError; end

    MANIFEST_PATH = Rails.root.join("data/pdr_official_corrections.json")

    def initialize(source: nil, dataset: Dataset.new, manifest: nil)
      @dataset = dataset
      @manifest = manifest || JSON.parse(MANIFEST_PATH.read)
      @source = source
    end

    def call(apply: false)
      @dataset.validate!
      validate_source!
      ApplicationRecord.transaction do
        # Use the importer's lock so an import cannot overwrite half a correction.
        ApplicationRecord.connection.execute("SELECT pg_advisory_xact_lock(hashtext('pdr-question-bank-import'))")
        entries = @manifest.fetch("entries")
        unsafe!("Повторення ID у виправленнях") unless entries.map { |entry| entry.fetch("id") }.uniq.size == entries.size
        prepared = entries.map { |entry| prepare(entry) }
        prepared.each do |item|
          next unless apply && item[:result][:changed]
          question = item[:question]
          if item[:result][:from] != item[:result][:to]
            question.answer_options.update_all(correct: false)
            question.answer_options.find_by!(position: item[:result][:to]).update!(correct: true)
          end
          question.update!(verification_status: item[:status], needs_review: item[:review])
        end
        prepared.map { |item| item[:result] }
      end
    end

    private

    def validate_source!
      expected = @manifest.fetch("source")
      unsafe!("Виправлення призначені для іншого Anki-набору") unless
        expected.fetch("repository") == @dataset.manifest.fetch("repository") &&
        expected.fetch("revision") == @dataset.manifest.fetch("revision") &&
        expected.fetch("dataset_sha256") == @dataset.checksum
      @source ||= QuestionSource.find_by(repository_url: expected.fetch("repository"), revision: expected.fetch("revision"))
      unsafe!("Потрібну редакцію не імпортовано") unless @source&.imported_at
      unsafe!("Ревізія або контрольна сума імпортованої бази не збігається") unless
        @source.repository_url == expected.fetch("repository") && @source.revision == expected.fetch("revision") &&
        @source.dataset_sha256 == expected.fetch("dataset_sha256")
    end

    def prepare(entry)
      id = entry.fetch("id")
      row = @dataset.questions.find { |question| question.fetch("id") == id }
      unsafe!("Невідоме питання #{id}") unless row
      question = @source.questions.includes(:answer_options).find_by(source_key: id)
      unsafe!("Не знайдено імпортоване питання #{id}") unless question
      options = question.answer_options.sort_by(&:position)
      unsafe!("Текст, варіанти або оригінальні дані #{id} змінено") unless
        question.section.code == row.fetch("section") && question.number == row.fetch("number") &&
        question.body == row.fetch("text").squish && question.source_payload == row &&
        options.map(&:position) == (1..row.fetch("options").size).to_a &&
        options.map(&:body) == row.fetch("options").map(&:squish)
      replacement = entry.fetch("correct_number")
      unsafe!("Некоректний номер відповіді #{id}") unless replacement.nil? || replacement.is_a?(Integer)
      target = replacement || row.fetch("correctNumber")
      review = entry.fetch("needs_review")
      unsafe!("Некоректне виправлення #{id}") unless target.is_a?(Integer) &&
        (1..options.size).cover?(target) && [true, false].include?(review) &&
        (entry["correct_number"].present? || review)
      current = options.select(&:correct?).map(&:position)
      unsafe!("Непередбачена поточна відповідь #{id}: #{current.inspect}") unless
        current == [row.fetch("correctNumber")] || current == [target]
      status = review ? "official-review" : "official-pdf"
      changed = current.first != target || question.needs_review != review || question.verification_status != status
      { question: question, review: review, status: status,
        result: { id: id, from: current.first, to: target, needs_review: review, changed: changed } }
    end

    def unsafe!(message)
      raise UnsafeCorrection, message
    end
  end
end
