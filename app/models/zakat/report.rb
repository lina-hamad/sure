# Everything the Zakat page shows for one user.
class Zakat::Report
  MONTHS = 12

  Month = Data.define(:date, :net_base, :estimate, :incomplete)

  attr_reader :user, :profile, :today

  def initialize(user:, profile:, today: Date.current)
    @user = user
    @profile = profile
    @today = today
  end

  def hawl
    @hawl ||= profile.hawl(today)
  end

  def assessment
    @assessment ||= Zakat::Assessment.new(user: user, date: hawl.assess_on, profile: profile)
  end

  def quote
    return @quote if defined?(@quote)

    @quote = Zakat::MetalPrice.quote(date: hawl.assess_on, currency: assessment.currency, profile: profile)
  end

  def nisab
    assessment.nisab(quote)
  end

  # Nothing is due on a completed year that began below the nisab. Only the start
  # and the end of the year are checked, not the days between.
  def zakat_due
    due = assessment.zakat_due(quote)
    due && below_nisab_at_start? ? Money.new(0, assessment.currency) : due
  end

  # The position on the day the completed year began, measured against the same
  # nisab as the headline figure.
  def start_assessment
    return unless hawl.complete?

    @start_assessment ||= assessment_on(hawl.start_on)
  end

  def below_nisab_at_start?
    return false unless start_assessment && nisab

    start_assessment.net_base < nisab
  end

  # Month-end estimates, newest first, for months with at least one balance
  # record. Each month is measured against the same nisab as the headline figure
  # and ignores the lunar year.
  def months
    @months ||= (1..MONTHS).filter_map do |months_ago|
      date = (today << months_ago).end_of_month
      month = assessment_on(date)
      next if month.lines.none?(&:recorded)

      Month.new(date: date, net_base: month.net_base, estimate: month.zakat_due(quote), incomplete: month.incomplete?)
    end
  end

  private
    def assessment_on(date)
      Zakat::Assessment.new(user: user, date: date, profile: profile, accounts: assessment.accounts,
                            classifications: assessment.classifications)
    end
end
