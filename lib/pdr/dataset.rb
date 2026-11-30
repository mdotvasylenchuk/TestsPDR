require "json"
require "pathname"
require "digest"
require "set"

module Pdr
  class Dataset
    class Invalid < StandardError; end

    ROOT = Pathname.new(File.expand_path("../../data/pdr_anki_deck", __dir__)).freeze
    VERIFIED_STATUSES = %w[ocr+template+brut template+brut manual brut-only brut-unconfirmed official-pdf official-review].freeze
    REVIEW_STATUSES = %w[brut-only brut-unconfirmed official-review].freeze
    CATEGORIES = %w[A1 A B1 B C1 C D1 D BE C1E CE D1E DE T].freeze
    CATEGORY_RANGES = {
      (40..43) => %w[A1 A], (44..47) => %w[B1 B], (48..51) => %w[C1 C],
      (52..55) => %w[D1 D], (56..59) => %w[BE C1E CE D1E DE], (60..63) => %w[T]
    }.freeze

    attr_reader :root, :questions, :sections, :manifest, :raw_json

    def initialize(root: ROOT)
      @root = Pathname.new(root).expand_path
      @raw_json = @root.join("data/questions.json").read
      data = JSON.parse(@raw_json)
      @questions = data.fetch("questions")
      @sections = data.fetch("sections")
      @manifest = JSON.parse(@root.join("manifest.json").read)
    rescue JSON::ParserError, KeyError, Errno::ENOENT => error
      raise Invalid, "Неможливо прочитати набір: #{error.message}"
    end

    def validate!
      fail!("Відсутні розділи або питання") unless sections.is_a?(Array) && questions.is_a?(Array) && sections.any? && questions.any?
      codes = sections.map { |section| section.fetch("id") }
      fail!("Повторення кодів розділів") unless codes.uniq == codes
      sections.each do |section|
        fail!("Некоректний розділ") unless section["id"].is_a?(String) && section["id"].match?(/\A\d+(?:\.\d+)?\z/) && present_text?(section["name"])
        categories_for(section["id"])
      end

      ids = Set.new
      numbers = Hash.new { |hash, key| hash[key] = [] }
      questions.each do |question|
        id = question["id"]
        fail!("Некоректний або повторний ID #{id.inspect}") unless id.is_a?(String) && ids.add?(id)
        fail!("Невідомий розділ у #{id}") unless codes.include?(question["section"])
        number = question["number"]
        fail!("Некоректна нумерація у #{id}") unless number.is_a?(Integer) && number.positive? && id == "#{question['section']}-#{number}"
        numbers[question["section"]] << number
        fail!("Порожнє питання #{id}") unless present_text?(question["text"])
        options = question["options"]
        fail!("Некоректні варіанти #{id}") unless options.is_a?(Array) && (2..9).cover?(options.size) && options.all? { |text| present_text?(text) }
        correct = question["correctNumber"]
        fail!("Некоректна відповідь #{id}") unless correct.is_a?(Integer) && (1..options.size).cover?(correct) && question["correctIndex"] == correct - 1
        fail!("Невідомий статус перевірки #{id}") unless VERIFIED_STATUSES.include?(question["verified"])
        fail!("Відсутня сторінка PDF у #{id}") unless question["page"].is_a?(Integer) && question["page"].positive?
        fail!("Некоректний список зображень #{id}") unless question["images"].is_a?(Array)
        question["images"].each { |path| image_path(path) }
      end
      codes.each do |code|
        found = numbers[code].sort
        fail!("Пропуск або дубль номерів у розділі #{code}") unless found.any? && found == (1..found.size).to_a
      end
      verify_checksums!
      self
    rescue KeyError, TypeError => error
      raise Invalid, "Некоректна структура набору: #{error.message}"
    end

    def categories_for(section_code)
      number = section_code.to_i
      return CATEGORIES if (1..39).cover?(number)
      pair = CATEGORY_RANGES.find { |range, _| range.cover?(number) }
      fail!("Невідомі категорії розділу #{section_code}") unless pair
      pair.last
    end

    def image_path(relative_path)
      fail!("Некоректний шлях зображення #{relative_path.inspect}") unless relative_path.is_a?(String) && relative_path.match?(/\Aimages\/[A-Za-z0-9_-]+\.(?:png|jpe?g)\z/)
      path = root.join("data", relative_path)
      fail!("Відсутнє зображення #{relative_path}") unless path.file?
      fail!("Зображення поза каталогом набору") unless path.realpath.to_s.start_with?(root.join("data/images").realpath.to_s + File::SEPARATOR)
      path
    end

    def checksum
      Digest::SHA256.hexdigest(raw_json)
    end

    def report
      {
        questions: questions.size, sections: sections.size,
        answer_options: questions.sum { |q| q.fetch("options").size },
        images: questions.sum { |q| q.fetch("images").size },
        needs_review: questions.count { |q| REVIEW_STATUSES.include?(q["verified"]) },
        category_b: questions.count { |q| categories_for(q["section"]).include?("B") },
        verification: questions.group_by { |q| q["verified"] }.transform_values(&:size)
      }
    end

    private

    def verify_checksums!
      checksums = JSON.parse(root.join("checksums.json").read)
      checked = Set.new
      checksums.each do |entry|
        path = root.join(entry.fetch("path")).expand_path
        fail!("Шлях контрольної суми поза набором") unless path.to_s.start_with?(root.to_s + File::SEPARATOR)
        fail!("Відсутній або змінений файл #{entry['path']}") unless path.file? && path.realpath.to_s.start_with?(root.realpath.to_s + File::SEPARATOR) && Digest::SHA256.file(path).hexdigest == entry.fetch("sha256")
        checked.add(entry.fetch("path"))
      end
      required = %w[data/questions.json manifest.json] + questions.flat_map { |q| q["images"].map { |path| "data/#{path}" } }
      fail!("Неповний перелік контрольних сум") unless required.all? { |path| checked.include?(path) }
    rescue Errno::ENOENT => error
      raise Invalid, error.message
    end

    def present_text?(text)
      text.is_a?(String) && !text.strip.empty?
    end

    def fail!(message)
      raise Invalid, message
    end
  end
end
