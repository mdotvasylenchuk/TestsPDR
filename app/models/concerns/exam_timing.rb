module ExamTiming
  def timed?
    expires_at.present?
  end

  def expired?(at: Time.current)
    !completed? && timed? && at >= expires_at
  end

  def timed_out?
    completed? && timed? && completed_at >= expires_at
  end

  def remaining_seconds(at: Time.current)
    return nil unless timed?
    [(expires_at - at).ceil, 0].max
  end
end
