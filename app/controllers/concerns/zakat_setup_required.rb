# The Zakat pages need the user's fiqh choices first. Until the first-time setup
# is finished, they send the user to it.
module ZakatSetupRequired
  extend ActiveSupport::Concern

  included do
    before_action :require_zakat_setup
  end

  private
    def zakat_profile
      @zakat_profile ||= Current.user.zakat_profile || Current.user.build_zakat_profile
    end

    def require_zakat_setup
      redirect_to zakat_setup_path unless zakat_profile.set_up?
    end
end
