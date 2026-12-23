class Audience < ApplicationRecord
  # Guests have no user: they joined with just a name (and the passcode, if set), without an account
  belongs_to :user, optional: true
  belongs_to :round
  has_many :votes, dependent: :destroy

  validates :name, presence: true
  validates :user_id, uniqueness: { scope: :round_id }, allow_nil: true
  # Attendees go by the name they enter on joining, so no two join a meeting under the same one
  validates :name, uniqueness: { scope: :round_id, case_sensitive: false }, on: :create, if: -> { name.present? }

  scope :guests, -> { where(user_id: nil) }

  # Results show who hasn't voted yet, which changes as attendees join or leave
  after_create_commit -> { broadcast_refresh_later_to [round, :results] }
  after_destroy_commit -> { broadcast_refresh_later_to [round, :results] }

  def guest?
    user_id.nil?
  end

  def assign_my_votes_to_agenda_items(agenda_items)
    my_votes = votes.where(agenda_item: agenda_items)
    agenda_items.collect do |cont|
      cont.my_vote = my_votes.find { |v| v.agenda_item_id == cont.id }
      cont
    end
  end
end
