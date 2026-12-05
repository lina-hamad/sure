# "My Assets": the user's owned accounts grouped by Zakat type, starting with
# Cash & Savings. Read-only; how an account counts is changed on the Zakat page.
class Zakat::AssetsController < ApplicationController
  include ZakatSetupRequired

  def index
    assessment = Zakat::Assessment.new(user: Current.user, date: Date.current, profile: zakat_profile)
    @overview = Zakat::AssetsOverview.new(assessment)
    @breadcrumbs = [ [ t("breadcrumbs.home"), root_path ], [ t("zakat.show.title"), zakat_path ], [ t("zakat_assets.title"), nil ] ]
  end
end
