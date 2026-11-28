require "test_helper"

class UserTest < ActiveSupport::TestCase
  test "one character passwords are allowed and stored as a digest" do
    user = User.create!(login: "  My_Login  ", password: "1", password_confirmation: "1")
    assert_equal "my_login", user.login
    refute_equal "1", user.password_digest
    assert_equal user, user.authenticate("1")
    refute user.authenticate("wrong")
  end

  test "login is unique after normalization" do
    User.create!(login: "Tester", password: "1")
    duplicate = User.new(login: " TESTER ", password: "2")
    refute duplicate.valid?
    assert duplicate.errors.of_kind?(:login, :taken)
  end

  test "empty passwords and mismatched confirmations are rejected" do
    refute User.new(login: "empty", password: "").valid?
    refute User.new(login: "mismatch", password: "1", password_confirmation: "2").valid?
  end
end
