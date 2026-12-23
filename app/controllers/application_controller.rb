class ApplicationController < ActionController::Base
  around_action :switch_locale

  def require_signin
    unless signed_in?
      session[:intended_url] = request.url
      redirect_to signin_url, notice: t("flash.not_signed_in")
    end
  end

  def require_signout
    if signed_in?
      redirect_to user_url(current_user.another_id), notice: t("flash.already_signed_in")
    end
  end

  def current_user
    @current_user ||= User.find_by(id: session[:user_id]) if session[:user_id]
  end
  helper_method :current_user

  def signed_in?
    !current_user.nil?
  end
  helper_method :signed_in?

  def require_admin
    if !admin_user?
      redirect_to user_url(current_user.another_id), notice: t("flash.admin_only")
    end
  end

  def admin_user?
    signed_in? && current_user.admin?
  end
  helper_method :admin_user?

  def set_round
    @round = Round.find_by(another_id: params[:round_id])
    redirect_to root_url, alert: t("flash.meeting_not_found") unless @round
  end

  # My attendance in @round: by account when signed in, else as a guest on this browser
  def require_audience
    @audience = signed_in? ? @round.audiences.find_by(user: current_user) : guest_audience(@round)
    return if @audience

    join_url = signed_in? ? new_round_audience_url(@round) : new_round_guest_url(@round)
    redirect_to join_url, notice: t("flash.join_first")
  end

  private

  # The guest who joined this meeting from this browser; nil once the organizer removes them
  def guest_audience(round)
    id = cookies.encrypted[guest_cookie(round)]
    round.audiences.guests.find_by(id: id) if id
  end

  # Kept in its own cookie rather than the session, so closing the browser doesn't lose a guest their place
  def remember_guest(audience)
    cookies.encrypted[guest_cookie(audience.round)] = { value: audience.id, expires: 30.days, httponly: true, same_site: :lax }
  end

  def guest_cookie(round)
    "guest_#{round.another_id}"
  end

  # The signed-in user's chosen language, else the browser's, else English
  def switch_locale(&action)
    I18n.with_locale(current_user&.locale.presence || browser_locale || I18n.default_locale, &action)
  end

  # First language in Accept-Language (e.g. "ko-KR,ko;q=0.9,en;q=0.8") that the app has
  def browser_locale
    request.headers["Accept-Language"].to_s.scan(/([a-z]{2})(?:-[A-Za-z]+)?(?:;q=([\d.]+))?/i)
      .sort_by.with_index { |(_, q), i| [-(q || 1).to_f, i] }
      .map { |code, _| code.downcase.to_sym }
      .find { |code| I18n.available_locales.include?(code) }
  end
end
