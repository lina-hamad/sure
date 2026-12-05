# First-time Zakat setup: a welcome, then the fiqh choices (school, nisab,
# hawl, optional rules). Finishing it opens the user's assets.
class Zakat::SetupsController < ApplicationController
  STEPS = %w[welcome fiqh].freeze

  def show
    @profile = Current.user.zakat_profile || Current.user.build_zakat_profile(nisab_reached_on: Date.current)
    @step = STEPS.include?(params[:step]) ? params[:step] : "welcome"
  end

  def update
    @profile = Current.user.zakat_profile || Current.user.build_zakat_profile
    @profile.assign_attributes(setup_params)
    @profile.setup_completed_at ||= Time.current

    if @profile.save
      redirect_to zakat_assets_path, notice: t(".success"), status: :see_other
    else
      @step = "fiqh"
      render :show, status: :unprocessable_entity
    end
  end

  private
    def setup_params
      params.require(:zakat_profile).permit(:madhab, :nisab_metal, :calendar, :nisab_reached_on, :deduct_debts, :include_worn_jewelry)
    end
end
