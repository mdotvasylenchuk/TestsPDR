module AuthenticationHelpers
  def create_test_user(login: "tester", password: "1")
    User.create!(login: login, password: password, password_confirmation: password)
  end

  def sign_in_as(user, password: "1")
    post session_path, params: { login: user.login, password: password }
    assert_response :see_other
  end
end
