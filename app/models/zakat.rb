# Zakat on a user's own accounts. The rules, their sources and the known limits
# are documented in docs/zakat.md; keep the two in step.
module Zakat
  RATE = BigDecimal("0.025")
  # Weight of pure metal whose value is the nisab for money.
  NISAB_GRAMS = { "gold" => 85, "silver" => 595 }.freeze
  # A lunar (Hijri) year approximated in days.
  LUNAR_YEAR_DAYS = 354

  def self.table_name_prefix
    "zakat_"
  end
end
