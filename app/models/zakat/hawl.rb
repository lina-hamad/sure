# Where a user stands in the lunar year.
#
# status        :not_set, :upcoming (first year still running) or :complete
# assess_on     the date balances and the gold price are read at
# next_due_on   the next anniversary after today, when known
# missed_years  completed years before the one being assessed
Zakat::Hawl = Data.define(:status, :assess_on, :next_due_on, :missed_years) do
  def self.for(anchor, today: Date.current)
    return new(status: :not_set, assess_on: today, next_due_on: nil, missed_years: 0) if anchor.nil?

    completed = (today - anchor).to_i / Zakat::LUNAR_YEAR_DAYS
    next_due_on = anchor + (completed + 1) * Zakat::LUNAR_YEAR_DAYS

    if completed.zero?
      new(status: :upcoming, assess_on: today, next_due_on: next_due_on, missed_years: 0)
    else
      new(status: :complete, assess_on: anchor + completed * Zakat::LUNAR_YEAR_DAYS, next_due_on: next_due_on, missed_years: completed - 1)
    end
  end

  def complete?
    status == :complete
  end
end
