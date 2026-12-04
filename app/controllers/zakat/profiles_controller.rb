class Zakat::ProfilesController < ApplicationController
  def update
    profile = Current.user.zakat_profile || Current.user.build_zakat_profile
    profile.assign_attributes(profile_params)
    if profile.manual_gold_price_changed?
      profile.manual_gold_price_currency = profile.manual_gold_price && Current.family.currency
    end

    if profile.save
      redirect_to zakat_path, notice: t(".success"), status: :see_other
    else
      redirect_to zakat_path, alert: profile.errors.full_messages.to_sentence, status: :see_other
    end
  end

  private
    def profile_params
      params.require(:zakat_profile).permit(:last_paid_on, :nisab_reached_on, :manual_gold_price)
    end
end
