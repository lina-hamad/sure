class ZakatController < ApplicationController
  before_action :set_assessment

  def show
    @writable_account_ids = Current.family.accounts.writable_by(Current.user).pluck(:id).to_set
  end

  # The month-by-month table, loaded only when its panel is opened.
  def monthly
    render partial: "zakat/monthly", locals: { assessment: @assessment }
  end

  private
    def set_assessment
      @profile = Current.user.zakat_profile || Current.user.build_zakat_profile
      @assessment = Zakat::Assessment.new(Current.user, profile: @profile, date: requested_date)
    end

    def requested_date
      Date.iso8601(params[:date]) if params[:date].present?
    rescue Date::Error
      nil
    end
end
