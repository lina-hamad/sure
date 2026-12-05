# "My Assets": the user's owned accounts grouped by Zakat type, starting with
# Cash & Savings, and a quick "Add Asset" dialog. The dialog creates an
# ordinary Sure account (the same one its own forms make) and saves its Zakat
# details with it; property is left to Sure's property form, which asks the
# facts the property classifier needs.
class Zakat::AssetsController < ApplicationController
  include ZakatSetupRequired

  # Sure's subtype for the types that imply one.
  SUBTYPES = { "retirement_pretax" => "401k", "retirement_after_tax" => "roth_ira", "crypto_traded" => "exchange" }.freeze

  def index
    assessment = Zakat::Assessment.new(user: Current.user, date: Date.current, profile: zakat_profile)
    @overview = Zakat::AssetsOverview.new(assessment)
    @breadcrumbs = [ [ t("breadcrumbs.home"), root_path ], [ t("zakat.show.title"), zakat_path ], [ t("zakat_assets.title"), nil ] ]
  end

  def new
    @account = new_account
  end

  def create
    type = Zakat::AssetType.find(zakat_params[:asset_type])
    return head :unprocessable_entity unless type && self.class.quick_types.include?(type)
    return fail_with(t("zakat_quick_asset.invalid")) if params.dig(:account, :balance).to_d.negative?

    saved = Account.transaction do
      @account = Current.family.accounts.create_and_sync(account_attributes(type), opening_balance_date: opening_balance_date)
      Zakat::AssetDetails.new(user: Current.user, account: @account).save(zakat_params.merge(track: "1")) || raise(ActiveRecord::Rollback)
    end

    if saved
      flash[:notice] = t("zakat_quick_asset.saved", name: @account.name)
      redirect_to params[:next] == "another" ? zakat_new_asset_path : zakat_assets_path
    else
      fail_with(t("zakat_quick_asset.invalid"))
    end
  rescue ActiveRecord::RecordInvalid => e
    fail_with(e.record.errors.full_messages.to_sentence)
  end

  # Every type that is entered as a value; property has its own form.
  def self.quick_types
    Zakat::AssetType::ALL.values.reject { |type| type.accountable == "Property" }
  end

  private
    def new_account
      Current.family.accounts.build(accountable: OtherAsset.new, currency: Current.family.currency)
    end

    def account_attributes(type)
      name = params.dig(:account, :name).to_s.strip.presence || t("zakat_asset.types.#{type.key}.name")
      {
        name: name.first(255),
        balance: params.dig(:account, :balance).to_d,
        currency: Current.family.currency,
        accountable_type: type.accountable,
        accountable_attributes: {},
        subtype: SUBTYPES[type.key],
        owner: Current.user
      }.compact
    end

    def opening_balance_date
      date = params.dig(:account, :opening_balance_date).presence&.to_date
      date && date <= Date.current ? date : Date.current
    rescue Date::Error
      Date.current
    end

    def zakat_params
      params.require(:zakat).permit(*Zakat::AssetDetails::FIELDS)
    end

    def fail_with(message)
      @account = new_account
      @error_message = message
      render :new, status: :unprocessable_entity
    end
end
