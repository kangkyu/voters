# Joining a meeting without an account: with a name, and the passcode if the meeting has one
class GuestsController < ApplicationController
  before_action :set_round
  before_action :require_guest_entry

  # Passcodes are short, so guessing is slowed. The limit is loose:
  # everyone in the room may share one Wi-Fi address
  rate_limit to: 100, within: 10.minutes, only: :create, name: "guest-join-by-ip",
    with: -> { redirect_to new_round_guest_url(@round), alert: t("flash.too_many_tries") }

  def new
    # Signing in from this page comes back to the meeting
    session[:intended_url] = round_url(@round)
    @audience = @round.audiences.build
  end

  def create
    @audience = @round.audiences.build(name: params[:name].to_s.strip)

    unless @round.passcode_matches?(params[:passcode])
      @audience.errors.add(:base, :incorrect_passcode)
      render "new", status: :unprocessable_entity and return
    end

    if @audience.save
      remember_guest(@audience)
      redirect_to round_agenda_items_url(@round)
    else
      render "new", status: :unprocessable_entity
    end
  end

  private

  # The meeting link sorts out everyone else: signed in, or already attending
  def require_guest_entry
    redirect_to round_url(@round) if signed_in? || guest_audience(@round)
  end
end
