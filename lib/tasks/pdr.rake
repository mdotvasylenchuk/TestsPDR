namespace :pdr do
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
