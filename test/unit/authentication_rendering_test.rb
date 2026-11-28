ENV["RAILS_ENV"] ||= "test"
require_relative "../../config/environment"
require "minitest/autorun"

class AuthenticationRenderingTest < Minitest::Test
  class SignupUser
    include ActiveModel::Model
    attr_accessor :login, :password, :password_confirmation
    def self.model_name = ActiveModel::Name.new(self, nil, "User")
  end

  def test_login_form_uses_login_instead_of_email
    html = ApplicationController.render(template: "sessions/new")
    assert_includes html, 'name="login"'
    assert_includes html, 'name="password"'
    refute_includes html, 'type="email"'
    refute_includes html, 'minlength='
    assert_includes html, "Створити профіль"
  end

  def test_first_signup_explains_history_transfer_and_has_no_password_minimum
    html = ApplicationController.render(template: "registrations/new", assigns: { user: SignupUser.new, first_profile: true })
    assert_includes html, 'name="user[login]"'
    assert_includes html, 'name="user[password_confirmation]"'
    assert_includes html, "вся попередня історія"
    refute_includes html, 'type="email"'
    refute_includes html, 'minlength='
  end
end
