require_relative "question_rendering_test"

class StatisticsRenderingTest < Minitest::Test
  ViewQuestion = Struct.new(:id, :body, :source_key, :attempts_count, :correct_count, :incorrect_count, :last_answered_at) do
    include ActiveModel::Conversion
    def self.model_name = ActiveModel::Name.new(self, nil, "Question")
    def model_name = self.class.model_name
    def persisted? = true
  end

  def test_answered_question_counts_and_mistakes_sort_are_visible
    question = ViewQuestion.new(7, "Тестове питання?", "44-1", 5, 2, 3, Time.current)
    html = render_statistics([question], { questions: 1, attempts: 5, mistakes: 3 })
    assert_includes html, "Найбільше помилок"
    assert_equal "mistakes", Nokogiri::HTML.fragment(html).at_css("#sort option[selected]")["value"]
    assert_includes html, 'class="statistics-question-row'
    assert_includes html, "/statistics/questions/7"
    assert_includes html, "Тестове питання?"
    assert_includes html, "Правильно"
    assert_includes html, "Лише з помилками"
  end

  def test_empty_statistics_has_a_useful_message
    html = render_statistics([], { questions: 0, attempts: 0, mistakes: 0 })
    assert_includes html, "За цими умовами відповідей ще немає"
    refute_includes html, "statistics-question-row"
  end

  private

  def render_statistics(questions, summary)
    ApplicationController.render(template: "statistics/show", assigns: {
      questions: questions, summary: summary, categories: [], category: nil,
      query: "", sort: "mistakes", page: 1
    })
  end
end
