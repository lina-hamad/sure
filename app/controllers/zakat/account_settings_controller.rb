# The zakat answers about one account. Only people who can edit the account
# may change them, as with every other account setting.
class Zakat::AccountSettingsController < ApplicationController
  before_action :set_account

  def edit
    @setting = @account.zakat_account_setting || @account.build_zakat_account_setting
  end

  def update
    @setting = @account.zakat_account_setting || @account.build_zakat_account_setting

    if @setting.update(setting_params)
      redirect_to zakat_path, notice: t(".saved", account: @account.name)
    else
      render :edit, status: :unprocessable_entity
    end
  end

  private
    def set_account
      @account = Current.family.accounts.writable_by(Current.user).find(params[:id])
    end

    def setting_params
      params.require(:zakat_account_setting).permit(:category, :company_pays_zakat, :zakatable_percent)
    end
end
