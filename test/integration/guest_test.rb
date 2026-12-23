require "test_helper"

# Joining and voting without an account
class GuestTest < ActionDispatch::IntegrationTest
  setup do
    @round = rounds(:meeting) # organized by jimmy; john (Johnny) and gapbun (Gap) have joined
    @round.update!(passcode: "482915")
    @agenda_item = agenda_items(:item)
  end

  def sign_in(username)
    post session_path, params: { username: username, password: "tV7qLm2xRz9pWk4d" }
  end

  def join(name: "Mina", passcode: "482915")
    post round_guests_path(@round), params: { name: name, passcode: passcode }
  end

  def vote(choice = "favor")
    post round_agenda_item_votes_path(@round, @agenda_item), params: { choice: choice }
  end

  test "a guest follows the link, joins with a name and the passcode, and votes once" do
    get round_path(@round)
    assert_redirected_to new_round_guest_url(@round)
    follow_redirect!
    assert_select "input[name=name][required]"
    assert_select "input[name=passcode][required]"

    assert_no_difference("User.count") do
      assert_difference("@round.audiences.guests.count", 1) { join(name: " Mina ", passcode: "482 915") }
    end
    assert_redirected_to round_agenda_items_url(@round)
    follow_redirect!
    assert_select "button", "Favor"

    assert_difference("Vote.count", 1) do
      vote
      assert_response :success
      vote "against"
      assert_response :unprocessable_entity
    end
    guest = @round.audiences.guests.sole
    assert_equal "Mina", guest.name
    assert_equal "favor", guest.votes.sole.choice
    assert_nil guest.votes.sole.user_id
  end

  test "a guest coming back by the link goes straight to voting" do
    join
    get round_path(@round)
    assert_redirected_to round_agenda_items_url(@round)
    get new_round_guest_path(@round)
    assert_redirected_to round_url(@round)
    assert_no_difference("Audience.count") { join(name: "Another") }
  end

  test "several guests can join and vote in the same meeting" do
    %w[Mina Joon].each do |name|
      open_session do |guest|
        guest.post round_guests_path(@round), params: { name: name, passcode: "482915" }
        guest.post round_agenda_item_votes_path(@round, @agenda_item), params: { choice: "favor" }
        guest.assert_response :success
      end
    end
    assert_equal 2, @agenda_item.votes.where(user_id: nil).count
  end

  test "a wrong passcode, a blank name or a name in use doesn't join" do
    assert_no_difference "Audience.count" do
      join(passcode: "111111")
      assert_response :unprocessable_entity
      assert_select "li", "Passcode is incorrect"
      assert_select "input[name=name][value=Mina]"

      join(name: "  ")
      assert_response :unprocessable_entity
      assert_select "li", 1

      join(name: "johnny")
      assert_response :unprocessable_entity
      assert_select "li", /already used in this meeting/
    end
  end

  test "without a passcode set, a guest joins with just a name and votes" do
    @round.update!(passcode: nil)
    get round_path(@round)
    assert_redirected_to new_round_guest_url(@round)
    follow_redirect!
    assert_select "input[name=name][required]"
    assert_select "input[name=passcode]", 0

    assert_difference("@round.audiences.guests.count", 1) do
      post round_guests_path(@round), params: { name: "Mina" }
    end
    assert_redirected_to round_agenda_items_url(@round)
    assert_difference("Vote.count", 1) { vote }
  end

  test "a guest who joined keeps their place when the passcode is turned off" do
    join
    @round.update!(passcode: nil)
    get round_agenda_items_path(@round)
    assert_response :success
  end

  test "someone who hasn't joined can't see the agenda or vote" do
    get round_agenda_items_path(@round)
    assert_redirected_to new_round_guest_url(@round)
    assert_no_difference("Vote.count") { vote }
    assert_redirected_to new_round_guest_url(@round)
  end

  test "joining one meeting as a guest gives no access to another" do
    join
    other = users(:jimmy).rounds.create!(title: "Other", organizer_votes: false, passcode: "111111")
    get round_agenda_items_path(other)
    assert_redirected_to new_round_guest_url(other)
  end

  test "a guest can attend several meetings from one browser, with a name in each" do
    other = users(:jimmy).rounds.create!(title: "Other", organizer_votes: false).reload
    item = other.agenda_items.create!(name: "Budget")
    join(name: "Mina")
    get round_path(other)
    assert_redirected_to new_round_guest_url(other)
    post round_guests_path(other), params: { name: "Mina Kim" }
    assert_redirected_to round_agenda_items_url(other)

    # Still attending both, and voting in each under that meeting's name
    vote
    post round_agenda_item_votes_path(other, item), params: { choice: "against" }
    assert_equal "Mina", @agenda_item.votes.sole.audience.name
    assert_equal "Mina Kim", item.votes.sole.audience.name
    [@round, other].each do |round|
      get round_path(round)
      assert_redirected_to round_agenda_items_url(round)
    end
  end

  test "signing in from the guest page comes back to the meeting" do
    get new_round_guest_path(@round)
    assert_select "a[href='#{signin_path}']", "Sign in"
    sign_in "john"
    assert_redirected_to round_url(@round)
    get new_round_guest_path(@round)
    assert_redirected_to round_url(@round)
  end

  test "the organizer sees guests, counts them, and can remove one with their votes" do
    join
    vote
    guest = @round.audiences.guests.sole
    assert_includes @round.other_attendees, guest

    organizer = open_session
    organizer.post session_path, params: { username: "jimmy", password: "tV7qLm2xRz9pWk4d" }
    organizer.get owner_round_audiences_path(@round)
    organizer.assert_select "td", "Guest"
    organizer.get owner_round_minutes_path(@round)
    organizer.assert_response :success
    assert_difference("Vote.count", -1) { organizer.delete owner_round_audience_path(@round, guest) }

    get round_agenda_items_path(@round)
    assert_redirected_to new_round_guest_url(@round)
  end
end
