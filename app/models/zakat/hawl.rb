# Where a user stands in the Zakat year.
#
# status        :not_set, :upcoming (first year still running) or :complete
# start_on      the day the assessed or running year began, when known
# assess_on     the date balances and the metal price are read at
# next_due_on   the next anniversary after today, when known
# missed_years  completed years before the one being assessed
Zakat::Hawl = Data.define(:status, :start_on, :assess_on, :next_due_on, :missed_years) do
  def self.for(anchor, today: Date.current, year_days: Zakat::CALENDARS.dig("hijri", :year_days))
    return new(status: :not_set, start_on: nil, assess_on: today, next_due_on: nil, missed_years: 0) if anchor.nil?

    completed = (today - anchor).to_i / year_days
    next_due_on = anchor + (completed + 1) * year_days

    if completed.zero?
      new(status: :upcoming, start_on: anchor, assess_on: today, next_due_on: next_due_on, missed_years: 0)
    else
      assess_on = anchor + completed * year_days
      new(status: :complete, start_on: assess_on - year_days, assess_on: assess_on, next_due_on: next_due_on,
          missed_years: completed - 1)
    end
  end

  def complete?
    status == :complete
  end
end
