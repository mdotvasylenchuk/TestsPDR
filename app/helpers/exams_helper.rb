module ExamsHelper
  def exam_mode_name(exam)
    { "learning" => "Навчання", "exam" => "Іспит", "mistakes" => "Робота над помилками" }.fetch(exam.mode)
  end

  def exam_answer_label(item)
    return "Без відповіді" unless item.answered?
    item.correct ? "Правильно" : "Помилка"
  end

  def exam_number_class(item, current_item)
    classes = ["exam-number"]
    classes << (item.correct ? "exam-number-correct" : "exam-number-incorrect") if item.answered?
    if item.id == current_item.id
      classes << "exam-number-current"
      classes << "exam-number-current-unanswered" unless item.answered?
    end
    classes
  end

  def exam_timer_text(seconds)
    format("%02d:%02d", seconds / 60, seconds % 60)
  end
end
