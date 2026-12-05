class Zakat::ProfilesController < ApplicationController
  def update
    profile = Current.user.zakat_profile || Current.user.build_zakat_profile

    if profile.update(profile_params)
      redirect_to zakat_path, notice: t(".success"), status: :see_other
    else
      redirect_to zakat_path, alert: profile.errors.full_messages.to_sentence, status: :see_other
    end
  end

  private
    # The metal price always comes from the market. A figure typed by the user
    # would let them move their own nisab.
    def profile_params
      params.require(:zakat_profile).permit(
        :last_paid_on, :nisab_reached_on, :nisab_metal, :deduct_debts, :include_worn_jewelry, :calendar
      )
    end
end
