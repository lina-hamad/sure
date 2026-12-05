class Zakat::ProfilesController < ApplicationController
  def update
    profile = Current.user.zakat_profile || Current.user.build_zakat_profile
    profile.assign_attributes(profile_params)
    stamp_price_currencies(profile)

    if profile.save
      redirect_to zakat_path, notice: t(".success"), status: :see_other
    else
      redirect_to zakat_path, alert: profile.errors.full_messages.to_sentence, status: :see_other
    end
  end

  private
    # A price the user types is in the family currency of that moment.
    def stamp_price_currencies(profile)
      Zakat::NISAB_GRAMS.each_key do |metal|
        next unless profile.attribute_changed?("manual_#{metal}_price")

        profile["manual_#{metal}_price_currency"] = profile["manual_#{metal}_price"] && Current.family.currency
      end
    end

    def profile_params
      params.require(:zakat_profile).permit(
        :last_paid_on, :nisab_reached_on, :nisab_metal, :manual_gold_price, :manual_silver_price,
        :deduct_debts, :include_worn_jewelry, :calendar
      )
    end
end
