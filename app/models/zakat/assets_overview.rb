# What the "My Assets" page shows: the user's owned accounts today, grouped by
# Zakat type, with totals in the family currency. Built from the same
# Zakat::Assessment as the Zakat figure, so the two always agree.
#
# Cash & Savings is the first group done in full; the other asset types are
# listed together until each gets its own section.
class Zakat::AssetsOverview
  Row = Data.define(:line, :value) do
    delegate :account, :category, :status, :counted, :recorded, to: :line

    def overdrawn? = line.balance.amount.negative?
  end

  Group = Data.define(:key, :rows) do
    def total(currency) = rows.filter_map(&:value).select { |money| money.amount.positive? }.sum(Money.new(0, currency))
    def counted(currency) = rows.map(&:counted).sum(Money.new(0, currency))
  end

  CASH_CATEGORIES = %w[cash].freeze
  GOLD_CATEGORIES = %w[gold_silver jewelry_worn].freeze

  attr_reader :assessment

  def initialize(assessment)
    @assessment = assessment
  end

  def currency
    assessment.currency
  end

  def deduct_debts?
    assessment.profile.deduct_debts?
  end

  def asset_rows
    @asset_rows ||= rows.reject { |row| row.account.liability? }
  end

  def liability_rows
    @liability_rows ||= rows.select { |row| row.account.liability? }
  end

  def cash_group
    Group.new(key: "cash", rows: asset_rows.select { |row| row.category.in?(CASH_CATEGORIES) })
  end

  def gold_group
    Group.new(key: "gold", rows: asset_rows.select { |row| row.category.in?(GOLD_CATEGORIES) })
  end

  def other_group
    Group.new(key: "other", rows: asset_rows.reject { |row| row.category.in?(CASH_CATEGORIES + GOLD_CATEGORIES) })
  end

  # The sections of the My Assets page, in order, with their icons.
  SECTIONS = {
    "cash" => "wallet", "gold" => "gem", "investments" => "trending-up", "retirement" => "piggy-bank",
    "crypto" => "bitcoin", "business" => "building-2", "money_owed" => "hand-coins", "real_estate" => "house", "other" => "package"
  }.freeze

  TYPE_SECTIONS = {
    "gold_silver" => "gold", "gold_fund" => "gold", "trading_shares" => "investments", "long_term_shares" => "investments",
    "retirement_pretax" => "retirement", "retirement_after_tax" => "retirement", "crypto_held" => "crypto", "crypto_traded" => "crypto",
    "business_inventory" => "business", "business_cash" => "business", "business_equipment" => "business", "money_owed" => "money_owed"
  }.freeze

  CATEGORY_SECTIONS = {
    "cash" => "cash", "gold_silver" => "gold", "jewelry_worn" => "gold", "trading" => "investments", "long_term" => "investments",
    "retirement" => "retirement", "crypto" => "crypto", "trade_goods" => "business", "receivable" => "money_owed"
  }.freeze

  # Every section, empty ones included, so the page can list them all.
  def sections
    grouped = asset_rows.group_by { |row| section_for(row) }
    SECTIONS.keys.map { |key| Group.new(key: key, rows: grouped.fetch(key, [])) }
  end

  def section_for(row)
    return "real_estate" if row.account.accountable_type == "Property"

    TYPE_SECTIONS[row.line.classification&.asset_type] || CATEGORY_SECTIONS[row.category] || "other"
  end

  # Everything the user owns, at its value today, overdrawn accounts as zero.
  def total_assets
    sum(asset_rows.filter_map(&:value).select { |money| money.amount.positive? })
  end

  def total_liabilities
    sum(liability_rows.filter_map(&:value).select { |money| money.amount.positive? })
  end

  private
    def rows
      @rows ||= assessment.lines.map { |line| Row.new(line: line, value: converted(line)) }
    end

    # nil when the account's currency has no rate for the date.
    def converted(line)
      line.balance.exchange_to(currency, date: assessment.date)
    rescue Money::ConversionError
      nil
    end

    def sum(moneys)
      moneys.sum(Money.new(0, currency))
    end
end
