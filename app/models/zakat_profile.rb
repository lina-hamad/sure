# A member's own zakat settings. Zakat is a personal duty, so each user has one.
# The choices follow the project sheikh's rulings; see docs/zakat/rules.md.
class ZakatProfile < ApplicationRecord
  NISAB_BASES = %w[average gold silver].freeze
  DEBT_DEDUCTIONS = %w[none full].freeze
  CALENDARS = %w[hijri gregorian].freeze

  GOLD_NISAB_GRAMS = 85
  SILVER_NISAB_GRAMS = 595
  RATES = { "hijri" => BigDecimal("0.025"), "gregorian" => BigDecimal("0.02577") }.freeze
  YEAR_DAYS = { "hijri" => 354, "gregorian" => 365 }.freeze

  belongs_to :user

  validates :nisab_basis, inclusion: { in: NISAB_BASES }
  validates :debt_deduction, inclusion: { in: DEBT_DEDUCTIONS }
  validates :calendar, inclusion: { in: CALENDARS }
  validates :gold_price_per_gram, :silver_price_per_gram, numericality: { greater_than: 0 }, allow_nil: true
  validate :zakat_date_not_in_future

  def rate
    RATES.fetch(calendar)
  end

  def year_days
    YEAR_DAYS.fetch(calendar)
  end

  def deduct_debts?
    debt_deduction == "full"
  end

  def prices_set?
    gold_price_per_gram.present? && silver_price_per_gram.present?
  end

  def gold_nisab
    gold_price_per_gram * GOLD_NISAB_GRAMS if gold_price_per_gram
  end

  def silver_nisab
    silver_price_per_gram * SILVER_NISAB_GRAMS if silver_price_per_gram
  end

  # Nisab in the family currency, or nil until both metal prices are entered.
  def nisab
    return unless prices_set?

    case nisab_basis
    when "gold" then gold_nisab
    when "silver" then silver_nisab
    else (gold_nisab + silver_nisab) / 2
    end
  end

  private
    def zakat_date_not_in_future
      errors.add(:zakat_date, :in_future) if zakat_date && zakat_date > Date.current
    end
end
