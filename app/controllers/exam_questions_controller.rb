class ExamQuestionsController < ApplicationController
  def update
    exam = current_user.exams.find(params[:exam_id])
    item = exam.answer!(exam_question_id: params[:id], answer_option_id: params[:answer_option_id])
    if item && exam.exam? && !exam.completed?
      redirect_to exam_path(exam, position: exam.next_unanswered_position(after: item.position)), status: :see_other
    elsif item
      redirect_to exam_path(exam, position: item.position), status: :see_other
    else
      item = exam.exam_questions.find(params[:id])
      redirect_to exam_path(exam, position: item.position), status: :see_other
    end
  rescue Exam::InvalidAnswer => error
    item = exam.exam_questions.find(params[:id])
    redirect_to exam_path(exam, position: item.position), alert: error.message, status: :see_other
  rescue Exam::AlreadyCompleted
    item = exam.exam_questions.find(params[:id])
    redirect_to exam_path(exam, position: item.position), status: :see_other
  end
end
