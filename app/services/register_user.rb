class RegisterUser
  def self.call(user)
    User.transaction do
      User.connection.execute("SELECT pg_advisory_xact_lock(hashtext('tests-pdr-profile-registration'))")
      first_profile = !User.exists?
      user.save!
      if first_profile
        Exam.where(user_id: nil).update_all(user_id: user.id)
        AnswerAttempt.where(user_id: nil).update_all(user_id: user.id)
        MistakeReview.import_history!(user)
      end
      user
    end
  end
end
