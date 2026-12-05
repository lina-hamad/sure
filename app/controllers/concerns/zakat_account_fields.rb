# Lets Sure's account forms carry an optional Zakat section. Sure creates or
# updates the account as usual; afterwards, if the form was saved and the user
# owns the account and has set up Zakat, the section is saved too.
module ZakatAccountFields
  extend ActiveSupport::Concern

  included do
    after_action :save_zakat_details, only: %i[create update]
  end

  private
    # Runs after the action, or earlier when the action renders the saved form
    # itself (an active property's edit), so the page shows the new result.
    def save_zakat_details
      return if @zakat_details_saved
      return unless (response.redirect? || response.successful?) && params[:zakat].present?
      return unless @account&.persisted? && @account.errors.empty?
      return unless @account.owned_by?(Current.user) && Current.user.zakat_profile&.set_up?

      @zakat_details_saved = true
      Zakat::AssetDetails.new(user: Current.user, account: @account).save(zakat_params)
    end

    def zakat_params
      params.require(:zakat).permit(:track, *Zakat::AssetDetails::FIELDS, *Zakat::AssetDetails::PROPERTY_FIELDS)
    end
end
