class Zakat::Profile < ApplicationRecord
  belongs_to :user

  validates :user_id, uniqueness: true
  validates :nisab_metal, inclusion: { in: Zakat::NISAB_GRAMS.keys }
  validates :calendar, inclusion: { in: Zakat::CALENDARS.keys }
  validates :manual_gold_price, :manual_silver_price, numericality: { greater_than: 0 }, allow_nil: true
  validate :dates_not_in_future

  # The date the current year is counted from. The later date wins: wealth that
  # reached the nisab after the last payment starts a new year.
  def anchor_date
    [ last_paid_on, nisab_reached_on ].compact.max
  end

  def hawl(today = Date.current)
    Zakat::Hawl.for(anchor_date, today: today, year_days: Zakat::CALENDARS.fetch(calendar)[:year_days])
  end

  def rate
    Zakat::CALENDARS.fetch(calendar)[:rate]
  end

  private
    def dates_not_in_future
      %i[last_paid_on nisab_reached_on].each do |attribute|
        errors.add(attribute, :in_future) if self[attribute]&.future?
      end
    end
end
