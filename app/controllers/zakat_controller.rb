class ZakatController < ApplicationController
  include ZakatSetupRequired

  # Presses within this window share one price refresh.
  CALCULATE_COOLDOWN = 15.seconds

  before_action :set_report, except: :calculate

  # A ceiling on presses per user, whatever the browser sends.
  rate_limit to: 10, within: 1.minute, only: :calculate, by: -> { Current.user.id }, name: "zakat-calculate",
    with: -> { redirect_to zakat_path, alert: t("zakat.calculate.too_many") }

  def show
    @breadcrumbs = [ [ t("breadcrumbs.home"), root_path ], [ t("zakat.show.title"), nil ] ]
  end

  # Calculates again now, with today's gold or silver price fetched fresh. The
  # figure is computed from the accounts on every read and nothing is saved, so
  # pressing again cannot count anything twice. Presses close together share
  # one refresh: only the first in the cooldown asks the price provider again.
  def calculate
    if Rails.cache.write(calculate_lock_key, true, unless_exist: true, expires_in: CALCULATE_COOLDOWN)
      Zakat::MetalPrice.refresh(date: Date.current, currency: Current.family.currency, profile: zakat_profile)
    end

    redirect_to zakat_path, notice: t("zakat.calculate.done")
  end

  # The hawl line, loaded on its own when it scrolls into view: it reads one
  # balance per point, which the headline figure does not need to wait for.
  def timeline
    render partial: "zakat/timeline", locals: { timeline: @report.timeline }
  end

  private
    def set_report
      @report = Zakat::Report.new(user: Current.user, profile: zakat_profile)
    end

    def calculate_lock_key
      [ "zakat/calculate", Current.user.id ]
    end
end
