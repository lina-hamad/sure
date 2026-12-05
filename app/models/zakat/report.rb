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

  def zakat_due
    assessment.zakat_due(quote)
  end

  # Month-end estimates, newest first, for months with at least one balance
  # record. Each month is measured against the same nisab as the headline figure
  # and ignores the lunar year.
  def months
    @months ||= (1..MONTHS).filter_map do |months_ago|
      date = (today << months_ago).end_of_month
      month = Zakat::Assessment.new(user: user, date: date, profile: profile, accounts: assessment.accounts,
                                    classifications: assessment.classifications)
      next if month.lines.none?(&:recorded)

      Month.new(date: date, net_base: month.net_base, estimate: month.zakat_due(quote), incomplete: month.incomplete?)
    end
  end
end
