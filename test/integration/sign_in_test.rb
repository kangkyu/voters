require "test_helper"

class SignInTest < ActionDispatch::IntegrationTest
  setup do
    @round = rounds(:meeting)
  end

  test "signs in with the username in any case" do
    post session_path, params: { username: "JoHN", password: "tV7qLm2xRz9pWk4d" }
    assert_redirected_to root_path
    assert_equal users(:john).id, session[:user_id]
  end

  test "rejects a wrong password" do
    post session_path, params: { username: "john", password: "nope" }
    assert_response :unprocessable_entity
    assert_nil session[:user_id]
  end

  test "goes back to the page that asked for sign-in, then forgets it" do
    get new_round_path
    assert_redirected_to signin_url

    post session_path, params: { username: "john", password: "tV7qLm2xRz9pWk4d" }
    assert_redirected_to new_round_url
    assert_nil session[:intended_url]
  end

  test "signing in starts a fresh session" do
    get new_round_path
    before = session.id.to_s

    post session_path, params: { username: "john", password: "tV7qLm2xRz9pWk4d" }
    assert_not_equal before, session.id.to_s
  end

  test "signing out clears the whole session" do
    post session_path, params: { username: "john", password: "tV7qLm2xRz9pWk4d" }
    delete session_path
    assert_redirected_to new_session_url
    assert_nil session[:user_id]
  end

  test "signing up keeps the page that asked for sign-in" do
    get new_round_path
    post users_path, params: { user: { username: "newbie", password: "tV7qLm2xRz9pWk4d" } }
    assert_redirected_to new_round_url
    assert_equal User.find_by(username: "newbie").id, session[:user_id]
  end
end
