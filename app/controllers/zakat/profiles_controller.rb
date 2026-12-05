class Zakat::ProfilesController < ApplicationController
  def edit
    @profile = Current.user.zakat_profile || Current.user.build_zakat_profile
  end

  def update
    profile = Current.user.zakat_profile || Current.user.build_zakat_profile

    if profile.update(profile_params)
      redirect_to zakat_path, notice: t(".saved")
    else
      redirect_to zakat_path, alert: profile.errors.full_messages.to_sentence
    end
  end

  private
    def profile_params
      params.require(:zakat_profile).permit(:nisab_basis, :debt_deduction, :jewelry_wear_zakatable, :calendar, :zakat_date, :gold_price_per_gram, :silver_price_per_gram)
    end
end
