class Zakat::ClassificationsController < ApplicationController
  before_action :set_account

  # A blank category removes the user's choice, returning to the default.
  def update
    classification = Zakat::Classification.find_or_initialize_by(user: Current.user, account: @account)

    if classification_params[:category].blank?
      classification.destroy! if classification.persisted?
      redirect_to zakat_path, notice: t(".success"), status: :see_other
    elsif classification.update(classification_params)
      redirect_to zakat_path, notice: t(".success"), status: :see_other
    else
      redirect_to zakat_path, alert: classification.errors.full_messages.to_sentence, status: :see_other
    end
  end

  private
    # Only the owner decides how their wealth counts.
    def set_account
      @account = Current.user.owned_accounts.where(family_id: Current.family.id).find(params[:account_id])
    end

    # Debts are deducted in full or not at all by the profile's choice, so there
    # is no amount to take per account.
    def classification_params
      params.require(:zakat_classification).permit(:category)
    end
end
