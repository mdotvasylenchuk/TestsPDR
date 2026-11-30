require "json"

# Frozen data migration, independent of application models and future bank editions.
class AdoptCanonicalQuestionBank < ActiveRecord::Migration[8.1]
  def up
    snapshot = JSON.parse(File.read(File.expand_path("../data/20261130000000_canonical_question_bank.json", __dir__)))
    expected = snapshot.fetch("source")
    connection.transaction do
      connection.execute("SELECT pg_advisory_xact_lock(hashtext('pdr-question-bank-import'))")
      source = connection.select_one(<<~SQL)
        SELECT * FROM question_sources
        WHERE repository_url = #{quote(expected.fetch("repository"))} AND revision = #{quote(expected.fetch("revision"))}
        FOR UPDATE
      SQL
      next unless source
      next if source.fetch("dataset_sha256") == snapshot.fetch("target_sha256")
      unless source.fetch("dataset_sha256") == expected.fetch("dataset_sha256")
        raise ActiveRecord::MigrationError, "Невідома контрольна сума банку; автоматичне оновлення зупинено"
      end

      prepared = snapshot.fetch("changes").map do |change|
        before, after = change.values_at("before", "after")
        question = connection.select_one(<<~SQL)
          SELECT questions.*, sections.code AS section_code FROM questions
          JOIN sections ON sections.id = questions.section_id
          WHERE sections.question_source_id = #{Integer(source.fetch("id"))}
            AND questions.source_key = #{quote(before.fetch("id"))}
        SQL
        options = question && connection.select_all("SELECT * FROM answer_options WHERE question_id = #{Integer(question.fetch('id'))} ORDER BY position").to_a
        payload = question && question.fetch("source_payload")
        payload = JSON.parse(payload) if payload.is_a?(String)
        valid = question && payload == before && question.fetch("section_code") == before.fetch("section") &&
          question.fetch("number") == before.fetch("number") && question.fetch("source_page") == before.fetch("page") &&
          question.fetch("body") == before.fetch("text").split.join(" ") &&
          options.map { |option| option.fetch("position") } == (1..before.fetch("options").size).to_a &&
          options.map { |option| option.fetch("body") } == before.fetch("options").map { |body| body.split.join(" ") } &&
          [[before.fetch("correctNumber")], [after.fetch("correctNumber")]].include?(options.select { |option| option.fetch("correct") }.map { |option| option.fetch("position") })
        raise ActiveRecord::MigrationError, "Змінено дані питання #{before.fetch('id')}; оновлення зупинено" unless valid
        [question.fetch("id"), after]
      end

      prepared.each do |id, row|
        connection.execute("UPDATE answer_options SET correct = FALSE WHERE question_id = #{Integer(id)}")
        connection.execute("UPDATE answer_options SET correct = TRUE WHERE question_id = #{Integer(id)} AND position = #{Integer(row.fetch('correctNumber'))}")
        connection.execute(<<~SQL)
          UPDATE questions SET source_payload = #{quote(JSON.generate(row))}::jsonb,
            verification_status = #{quote(row.fetch("verified"))}, needs_review = #{row.fetch("verified") == "official-review" ? 'TRUE' : 'FALSE'}
          WHERE id = #{Integer(id)}
        SQL
      end
      connection.execute("UPDATE question_sources SET dataset_sha256 = #{quote(snapshot.fetch('target_sha256'))} WHERE id = #{Integer(source.fetch('id'))}")
    end
  end

  def down
    raise ActiveRecord::IrreversibleMigration, "Перевірені відповіді не повертаються до старих ключів"
  end

  private

  def quote(value)
    connection.quote(value)
  end
end
