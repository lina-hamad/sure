# The hawl line: net zakatable wealth across the year being assessed, every
# STEP_DAYS, against the nisab. It shows at a glance what the rule checks (the
# first and last day above the nisab) and, for information only, the dips in
# between, which the consultant's ruling ignores (only the start and end count).
#
# Each point reuses the report's per-date assessment, so a point is one balance
# query and the chart always agrees with the headline figure.
class Zakat::Timeline
  STEP_DAYS = 14

  Point = Data.define(:date, :net_base) do
    def below?(nisab) = net_base < nisab
  end

  attr_reader :report

  def initialize(report)
    @report = report
  end

  # The year being assessed; the year before today when no date is entered.
  def start_on
    report.hawl.start_on || end_on - report.year_days
  end

  def end_on
    report.hawl.assess_on
  end

  def nisab
    report.nisab
  end

  # A user with no balance records in the year has no line to draw: a flat zero
  # would read as "below the nisab" when there is simply nothing recorded.
  def available?
    nisab.present? && points.size >= 2 && dates.any? { |date| report.recorded_on?(date) }
  end

  def points
    @points ||= dates.map { |date| Point.new(date: date, net_base: report.net_base_on(date)) }
  end

  def above_at_start?
    !points.first.below?(nisab)
  end

  def above_at_end?
    !points.last.below?(nisab)
  end

  # Points strictly between the first and last day that fell under the nisab.
  # Only a year that began above the nisab can dip; one that began below never
  # started, and the start sentence already says so.
  def dips
    return [] unless above_at_start?

    points[1...-1].to_a.select { |point| point.below?(nisab) }
  end

  # The shape Sure's multi-series chart controller reads (see Reports::CategoryTrend).
  def as_json(*)
    {
      granularity: "week",
      currency: nisab.currency.iso_code,
      series: [
        { name: I18n.t("zakat.timeline.wealth"), color: "var(--color-green-600)", values: values { |point| point.net_base } },
        { name: I18n.t("zakat.timeline.nisab"), color: "var(--color-gray-400)", values: values { nisab } }
      ]
    }
  end

  private
    def dates
      return [] if end_on <= start_on

      list = (start_on..end_on).step(STEP_DAYS).to_a
      list << end_on unless list.last == end_on
      list
    end

    def values
      points.map do |point|
        {
          date: point.date.iso8601,
          label: I18n.l(point.date, format: :long),
          short_label: I18n.l(point.date, format: "%-d %b"),
          value: yield(point).amount.to_f
        }
      end
    end
end
