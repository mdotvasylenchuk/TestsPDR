module QuestionsHelper
  def option_class(option, attempt)
    return "answer-option" unless attempt
    return "answer-option answer-correct" if option.correct?
    return "answer-option answer-incorrect" if option.id == attempt.answer_option_id
    "answer-option"
  end
end
