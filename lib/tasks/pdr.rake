namespace :pdr do
  desc "Validate supplemental guidance coverage, source metadata and question edition without changing the database"
  task audit_question_guidance: :environment do
    puts JSON.pretty_generate(Pdr::QuestionGuidance.new.validate!)
  rescue Pdr::QuestionGuidance::Invalid => error
    abort "Перевірку довідок зупинено: #{error.message}"
  end

  desc "Validate complete question-to-rule coverage and Greenway URLs offline (does not change the database)"
  task audit_rule_references: :environment do
    puts JSON.pretty_generate(Pdr::RuleReferences.new.validate!)
  rescue Pdr::RuleReferences::Invalid => error
    abort "Перевірку прив’язок зупинено: #{error.message}"
  end

  desc "Import the bundled bank only when this revision is not present (keeps profiles and history)"
  task ensure_imported: :environment do
    dataset = Pdr::Dataset.new
    source = QuestionSource.find_by(repository_url: dataset.manifest.fetch("repository"), revision: dataset.manifest.fetch("revision"))
    if source&.imported_at && source.dataset_sha256 == dataset.checksum
      puts "База ПДР уже імпортована; профілі та історію збережено."
    else
      Rake::Task["pdr:import"].invoke
    end
  end

  desc "Validate the bundled question bank, images and checksums without a database"
  task :verify do
    require_relative "../pdr/dataset"
    dataset = Pdr::Dataset.new.validate!
    puts JSON.pretty_generate(dataset.report)
  end

  desc "Import PDRAnkiDeck into PostgreSQL (repeatable, transactional)"
  task import: :environment do
    source = Pdr::ImportDataset.new.call
    puts "Імпортовано: #{source.questions.count} питань, #{source.sections.count} розділів."
  end
end
