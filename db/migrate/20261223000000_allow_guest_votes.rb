# Guests attend without an account: their attendee and votes have no user
class AllowGuestVotes < ActiveRecord::Migration[8.1]
  def change
    change_column_null :votes, :user_id, true
  end
end
