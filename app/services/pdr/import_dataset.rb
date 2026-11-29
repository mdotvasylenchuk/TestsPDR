module Pdr
  class ImportDataset
    def initialize(dataset: Dataset.new)
      @dataset = dataset
    end

    def call
      @dataset.validate!
      ApplicationRecord.transaction do
        # Serialize importers, including the first import before the source row exists.
        ApplicationRecord.connection.execute("SELECT pg_advisory_xact_lock(hashtext('pdr-question-bank-import'))")
        source = QuestionSource.find_or_initialize_by(
          repository_url: @dataset.manifest.fetch("repository"), revision: @dataset.manifest.fetch("revision")
        )
        if source.persisted? && source.dataset_sha256 != @dataset.checksum
          raise Dataset::Invalid, "Набір змінився в межах тієї самої ревізії; імпорт зупинено"
        end
        source.update!(name: "PDRAnkiDeck by punjet", official_reference: "ГСЦ МВС, наказ №225 від 29.10.2025",
          license: @dataset.manifest.fetch("license"), dataset_sha256: @dataset.checksum, imported_at: Time.current)
        categories = Dataset::CATEGORIES.to_h { |code| [code, DrivingCategory.find_or_create_by!(code: code)] }
        sections = @dataset.sections.each_with_index.to_h do |row, index|
          section = source.sections.find_or_initialize_by(code: row.fetch("id"))
          section.update!(name: row.fetch("name").squish, position: index + 1)
          section.driving_categories = @dataset.categories_for(section.code).map { |code| categories.fetch(code) }
          [section.code, section]
        end

        Question.upsert_all(@dataset.questions.map { |row|
          { section_id: sections.fetch(row.fetch("section")).id, source_key: row.fetch("id"), number: row.fetch("number"),
            body: row.fetch("text").squish, source_page: row.fetch("page"), verification_status: row.fetch("verified"),
            needs_review: Dataset::REVIEW_STATUSES.include?(row.fetch("verified")), source_payload: row }
        }, unique_by: [:section_id, :number])
        questions = source.questions.index_by(&:source_key)

        # Clear flags within this transaction before moving the correct answer to another position.
        # Upserts retain option IDs, so previous answer attempts keep their foreign keys.
        AnswerOption.where(question_id: questions.values.map(&:id)).update_all(correct: false)
        options = @dataset.questions.flat_map do |row|
          row.fetch("options").each_with_index.map do |body, index|
            { question_id: questions.fetch(row.fetch("id")).id, position: index + 1,
              body: body.squish, correct: row.fetch("correctNumber") == index + 1 }
          end
        end
        AnswerOption.upsert_all(options, unique_by: [:question_id, :position])

        images = @dataset.questions.flat_map do |row|
          row.fetch("images").each_with_index.map do |path, index|
            { question_id: questions.fetch(row.fetch("id")).id, position: index + 1, source_path: path,
              sha256: Digest::SHA256.file(@dataset.image_path(path)).hexdigest }
          end
        end
        QuestionImage.upsert_all(images, unique_by: [:question_id, :position]) if images.any?
        CorrectOfficialAnswers.new(source: source, dataset: @dataset).call(apply: true)
        source
      end
    end
  end
end
