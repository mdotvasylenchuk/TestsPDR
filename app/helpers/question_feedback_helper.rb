module QuestionFeedbackHelper
  QUESTION_FEEDBACK_FORM_URL = "https://docs.google.com/forms/d/e/1FAIpQLSche-H2eVIZmAv25dDw8qXXTWWZAURl7rDk0Iu_08YkAr5CpQ/viewform".freeze
  QUESTION_FEEDBACK_CONTEXT_FIELD = "entry.1185835923".freeze

  def question_feedback_url(question, category: nil)
    context = "Питання #{question.source_key}\n#{question.body}\n#{question_url(question, category: category)}"
    query = Rack::Utils.build_query("usp" => "pp_url", QUESTION_FEEDBACK_CONTEXT_FIELD => context)
    "#{QUESTION_FEEDBACK_FORM_URL}?#{query}"
  end
end
