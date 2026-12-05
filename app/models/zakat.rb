# Zakat on a user's own accounts. The rules, their sources and the known limits
# are documented in docs/zakat.md; keep the two in step.
module Zakat
  # The rate and the length of a year for each calendar the user can follow.
  CALENDARS = {
    "hijri" => { rate: BigDecimal("0.025"), year_days: 354 },
    "gregorian" => { rate: BigDecimal("0.02577"), year_days: 365 }
  }.freeze
  # Weight of pure metal whose value is the nisab for money.
  NISAB_GRAMS = { "gold" => 85, "silver" => 595 }.freeze

  def self.table_name_prefix
    "zakat_"
  end
end
