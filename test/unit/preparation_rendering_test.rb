require_relative "question_rendering_test"

class PreparationRenderingTest < Minitest::Test
  Section = Struct.new(:id, :code, :name)
  Category = Struct.new(:code)
  class RenderingController < ApplicationController
    private
    def current_source = true
  end

  def test_preparation_groups_modes_and_retains_category_for_every_start_action
    html = RenderingController.render(template: "sections/index", assigns: {
      category: Category.new("C"),
      sections: [Section.new(1, "12", "ПРОЇЗД ПЕРЕХРЕСТЬ")], counts: { 1 => 22 }, review_count: 0, mistakes_count: 5
    })
    doc = Nokogiri::HTML.fragment(html)
    category_link = doc.at_css('a[href="/profile/edit"]')
    assert_equal "Категорія C", category_link.text.strip
    assert_equal "Змінити категорію C", category_link["aria-label"]
    assert_equal 3, doc.css(".mode-panel").count
    assert_equal ["C", "C", "C"], doc.css('form[action="/exams"] input[name="category"]').map { |input| input["value"] }
    assert_equal ["learning", "exam", "mistakes"], doc.css('input[name="mode"]').map { |input| input["value"] }
    assert_includes html, "Робота над помилками"
    assert_includes html, "topic-filter"
    assert_equal 2, doc.css('input[name="timed"]').count
    assert_equal "true", doc.at_css('input[name="timed"][checked]')["value"]
  end
end
