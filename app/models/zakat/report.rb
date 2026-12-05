# Everything the Zakat page shows for one user.
class Zakat::Report
  MONTHS = 12
  # Each earlier year needs its own metal price, so very old dates are cut off.
  MAX_PAST_YEARS = 10

  Month = Data.define(:date, :net_base, :estimate, :incomplete)

  # One completed year before the latest. status is :due, :below_nisab,
  # :below_at_start or :unknown; due is nil only when unknown.
  Year = Data.define(:end_on, :net_base, :nisab, :due, :status, :incomplete)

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

    @quote = quote_on(hawl.assess_on)
  end

  def nisab
    assessment.nisab(quote)
  end

  # Unpaid Zakat of earlier years that comes off the latest year. Like other debts,
  # it is deducted only when the user chooses to deduct debts.
  def earlier_unpaid
    profile.deduct_debts? ? unpaid_total(past_years) : zero
  end

  def net_base
    less(assessment.net_base, earlier_unpaid)
  end

  # Nothing is due on a completed year that began below the nisab. Only the start
  # and the end of the year are checked, not the days between.
  def zakat_due
    latest_due(earlier_unpaid)
  end

  # The position on the day the completed year began, measured against the same
  # nisab as the headline figure.
  def start_assessment
    return unless hawl.complete?

    @start_assessment ||= assessment_on(hawl.start_on)
  end

  def start_net_base
    less(start_assessment.net_base, earlier_unpaid) if start_assessment
  end

  def below_nisab_at_start?
    below_at_start?(earlier_unpaid)
  end

  # Completed, unpaid years before the latest one, oldest first.
  def past_years(deduct: profile.deduct_debts?)
    @past_years ||= {}
    @past_years[deduct] ||= build_past_years(deduct)
  end

  # Years older than MAX_PAST_YEARS, which are not calculated.
  def years_left_out
    [ hawl.missed_years - MAX_PAST_YEARS, 0 ].max
  end

  # Latest and earlier years together, nil when the latest amount is unknown.
  # Pass deduct: to see the result under the other opinion.
  def total_due(deduct: profile.deduct_debts?)
    years = past_years(deduct: deduct)
    latest = latest_due(deduct ? unpaid_total(years) : zero)
    latest && years.filter_map(&:due).sum(latest)
  end

  # False when a year or an account is missing from the total.
  def total_final?
    years_left_out.zero? && !assessment.incomplete? && past_years.none? { |year| year.due.nil? || year.incomplete }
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

  # Net zakatable wealth on any date, measured the way the headline figure is:
  # the same classifications and choices, less the same earlier unpaid Zakat.
  def net_base_on(date)
    less(assessment_on(date).net_base, earlier_unpaid)
  end

  # Whether any account has a balance record on or before the date.
  def recorded_on?(date)
    assessment_on(date).lines.any?(&:recorded)
  end

  def timeline
    @timeline ||= Zakat::Timeline.new(self)
  end

  def year_days
    Zakat::CALENDARS.fetch(profile.calendar).fetch(:year_days)
  end

  private
    def assessment_on(date)
      @assessments ||= {}
      @assessments[date] ||= Zakat::Assessment.new(user: user, date: date, profile: profile, accounts: assessment.accounts,
                                                   classifications: assessment.classifications)
    end

    def quote_on(date)
      Zakat::MetalPrice.quote(date: date, currency: assessment.currency, profile: profile)
    end

    def latest_due(earlier)
      return unless nisab

      net = less(assessment.net_base, earlier)
      return zero if below_at_start?(earlier) || net < nisab

      net * profile.rate
    end

    def below_at_start?(earlier)
      return false unless start_assessment && nisab

      less(start_assessment.net_base, earlier) < nisab
    end

    def build_past_years(deduct)
      count = [ hawl.missed_years, MAX_PAST_YEARS ].min
      unpaid = zero

      count.downto(1).map do |years_before|
        year = past_year(hawl.assess_on - years_before * year_days, deduct ? unpaid : zero)
        unpaid += year.due if year.due
        year
      end
    end

    def past_year(end_on, earlier)
      finish = assessment_on(end_on)
      start = assessment_on(end_on - year_days)
      threshold = finish.nisab(quote_on(end_on))
      net = less(finish.net_base, earlier)

      status, due =
        if threshold.nil? || [ start, finish ].any? { |day| day.lines.none?(&:recorded) }
          [ :unknown, nil ]
        elsif less(start.net_base, earlier) < threshold
          [ :below_at_start, zero ]
        elsif net < threshold
          [ :below_nisab, zero ]
        else
          [ :due, net * profile.rate ]
        end

      Year.new(end_on: end_on, net_base: net, nisab: threshold, due: due, status: status,
               incomplete: start.incomplete? || finish.incomplete?)
    end

    def unpaid_total(years)
      years.filter_map(&:due).sum(zero)
    end

    def less(amount, deduction)
      [ amount - deduction, zero ].max
    end

    def zero
      Money.new(0, assessment.currency)
    end
end
