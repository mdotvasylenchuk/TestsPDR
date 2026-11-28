ENV["RAILS_ENV"] ||= "test"
require_relative "../../config/environment"
require "minitest/autorun"

class ExamTimingTest < Minitest::Test
  TimedExam = Struct.new(:expires_at, :completed_at) do
    include ExamTiming
    def completed? = completed_at.present?
  end

  def test_untimed_exams_have_no_deadline
    exam = TimedExam.new
    refute exam.timed?
    refute exam.expired?(at: 1.year.from_now)
    assert_nil exam.remaining_seconds
  end

  def test_deadline_is_enforced_at_the_exact_boundary
    deadline = Time.utc(2026, 11, 25, 22, 20)
    exam = TimedExam.new(deadline)
    refute exam.expired?(at: deadline - 0.001)
    assert exam.expired?(at: deadline)
    assert_equal 1, exam.remaining_seconds(at: deadline - 0.1)
    assert_equal 0, exam.remaining_seconds(at: deadline + 1)
    assert_equal 1200, exam.remaining_seconds(at: deadline - 1200)
  end

  def test_completed_exam_keeps_its_original_finish_reason
    deadline = Time.utc(2026, 11, 25, 22, 20)
    finished_early = TimedExam.new(deadline, deadline - 1)
    timed_out = TimedExam.new(deadline, deadline)
    refute finished_early.timed_out?
    refute finished_early.expired?(at: deadline + 100)
    assert timed_out.timed_out?
    refute timed_out.expired?(at: deadline + 100)
  end
end
