class ZakatController < ApplicationController
  def show
    profile = Current.user.zakat_profile || Current.user.build_zakat_profile
    @report = Zakat::Report.new(user: Current.user, profile: profile)
    @breadcrumbs = [ [ t("breadcrumbs.home"), root_path ], [ t("zakat.show.title"), nil ] ]
  end
end
