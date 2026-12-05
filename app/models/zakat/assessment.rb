# Works out a user's zakat on a zakat date, step by step, from Sure's daily
# balances. Nothing is stored: Sure rebuilds balances whenever records are
# added, edited, deleted or imported (backdated ones included), so every
# visit reflects the latest data. The steps are described in docs/zakat/README.md.
class Zakat::Assessment
  SHARES_ESTIMATE_PERCENT = BigDecimal("25")
  MONTHS_IN_BREAKDOWN = 12

  attr_reader :user, :profile, :date

  def initialize(user, profile:, date: nil)
    @user = user
    @profile = profile
    @date = [ date || profile.zakat_date || Date.current, Date.current ].min
    @rates = {}
  end

  def currency
    family.currency
  end

  # Step 1: the accounts that count in the user's finances.
  def accounts
    @accounts ||= family.accounts
      .where(status: "active")
      .included_in_finances_for(user)
      .includes(:accountable, :zakat_account_setting)
      .alphabetically
      .to_a
  end

  # Steps 1-5 on the zakat date.
  def snapshot
    @snapshot ||= begin
      prefetch_balances([ date, hawl_start_date ])
      snapshot_on(date)
    end
  end

  # Step 6: the hawl. Only its start and its end count (sheikh, Q18).
  def hawl_start_date
    date - profile.year_days
  end

  def hawl_start_snapshot
    @hawl_start_snapshot ||= snapshot_on(hawl_start_date)
  end

  def hawl_complete?
    snapshot.meets_nisab? && hawl_start_snapshot.meets_nisab?
  end

  # Step 7.
  def zakat_due
    return Money.new(0, currency) unless hawl_complete?

    snapshot.base * profile.rate
  end

  def needs_prices?
    profile.nisab.nil?
  end

  def nisab
    profile.nisab && Money.new(profile.nisab, currency)
  end

  # The base and its zakat at the end of each of the last 12 months, ending on
  # the zakat date, so the user sees how and why the amount moved.
  def monthly
    @monthly ||= begin
      dates = month_dates
      prefetch_balances(dates)
      dates.map { |month_date| snapshot_on(month_date) }
    end
  end

  def notices
    snapshot.lines.filter_map { |line| line.category.notice }.uniq
  end

  def snapshot_on(on_date)
    balances = balances_on(on_date)
    lines = accounts.map { |account| build_line(account, balances[account.id], on_date) }
    Snapshot.new(date: on_date, lines: lines, currency: currency, nisab: profile.nisab, deduct_debts: profile.deduct_debts?, rate: profile.rate)
  end

  Line = Data.define(:account, :category, :balance, :counted, :estimated, :missing_rate) do
    def excluded? = !category.zakatable? && category.counts != :debt
    def debt? = category.counts == :debt
  end

  Snapshot = Data.define(:date, :lines, :currency, :nisab, :deduct_debts, :rate) do
    def asset_lines = lines.reject(&:debt?)
    def debt_lines = lines.select(&:debt?)

    def total_wealth = sum(asset_lines.map(&:balance).select { |money| money.amount.positive? })
    def zakatable_total = sum(asset_lines.map(&:counted))
    def debts_total = sum(debt_lines.map(&:balance))
    def debts_deducted
      return Money.new(0, currency) unless deduct_debts

      Money.new([ debts_total.amount, zakatable_total.amount ].min, currency)
    end

    def base = zakatable_total - debts_deducted

    def meets_nisab?
      nisab.present? && base.amount >= nisab
    end

    def zakat_if_due
      meets_nisab? ? base * rate : Money.new(0, currency)
    end

    private
      def sum(moneys)
        moneys.reduce(Money.new(0, currency), :+)
      end
  end

  private
    def family
      user.family
    end

    def month_dates
      (0...MONTHS_IN_BREAKDOWN).map { |i| i.zero? ? date : (date << i).end_of_month }.reverse
    end

    BalanceRow = Data.define(:end_balance, :end_cash_balance)

    # The latest balance of each account on or before the date, in the
    # account's own currency. Accounts with no balance yet count as zero.
    def balances_on(on_date)
      prefetch_balances([ on_date ]) unless balance_cache.key?(on_date)
      balance_cache.fetch(on_date)
    end

    def balance_cache
      @balance_cache ||= {}
    end

    # One query for every date and account: an index lookup of the latest
    # balance per account and date, instead of a query per date.
    LATEST_BALANCES_SQL = <<~SQL.squish
      SELECT d.on_date, a.account_id, b.end_balance, b.end_cash_balance
      FROM unnest(ARRAY[:dates]::date[]) AS d(on_date)
      CROSS JOIN unnest(ARRAY[:ids]::uuid[]) AS a(account_id)
      CROSS JOIN LATERAL (
        SELECT balances.end_balance, balances.end_cash_balance
        FROM balances
        JOIN accounts ON accounts.id = balances.account_id
        WHERE balances.account_id = a.account_id
          AND balances.date <= d.on_date
          AND balances.currency = accounts.currency
        ORDER BY balances.date DESC
        LIMIT 1
      ) b
    SQL

    def prefetch_balances(dates)
      missing = dates.uniq - balance_cache.keys
      return if missing.empty?

      missing.each { |on_date| balance_cache[on_date] = {} }
      ids = accounts.map(&:id)
      return if ids.empty?

      rows = Balance.connection.select_all(Balance.sanitize_sql([ LATEST_BALANCES_SQL, { dates: missing, ids: ids } ]))
      rows.each do |row|
        on_date = row["on_date"].is_a?(Date) ? row["on_date"] : Date.parse(row["on_date"].to_s)
        balance_cache[on_date][row["account_id"]] = BalanceRow.new(end_balance: row["end_balance"].to_d, end_cash_balance: row["end_cash_balance"].to_d)
      end
    end

    def build_line(account, balance_row, on_date)
      category = Zakat::Category.for(account)
      total = balance_row&.end_balance || 0
      cash = balance_row&.end_cash_balance || 0

      total_money = convert(total, account.currency, on_date)
      cash_money = convert(cash, account.currency, on_date)

      if total_money.nil? || cash_money.nil?
        zero = Money.new(0, currency)
        return Line.new(account: account, category: category, balance: zero, counted: zero, estimated: false, missing_rate: true)
      end

      counted, estimated = counted_amount(account, category, total_money, cash_money)
      Line.new(account: account, category: category, balance: total_money, counted: counted, estimated: estimated, missing_rate: false)
    end

    def counted_amount(account, category, total, cash)
      zero = Money.new(0, currency)
      positive_total = total.amount.positive? ? total : zero

      case category.counts
      when :full then [ positive_total, false ]
      when :jewelry then [ profile.jewelry_wear_zakatable? ? positive_total : zero, false ]
      when :shares then shares_amount(account, total, cash)
      else [ zero, false ]
      end
    end

    # Long-term shares (Q5, Q6, F1): the cash in the account always counts. The
    # holdings count only if the company does not pay zakat, at the zakatable
    # share the user entered from the company's report, else estimated at 25%.
    def shares_amount(account, total, cash)
      cash = Money.new(0, currency) unless account.accountable_type == "Investment"
      cash = Money.new(0, currency) if cash.amount.negative?
      holdings = total - cash
      setting = account.zakat_account_setting

      return [ cash, false ] if setting&.company_pays_zakat == "yes" || !holdings.amount.positive?

      percent = setting&.zakatable_percent
      estimated = percent.nil?
      percent ||= SHARES_ESTIMATE_PERCENT

      [ cash + holdings * (percent / 100), estimated ]
    end

    def convert(amount, from_currency, on_date)
      return Money.new(amount, currency) if from_currency == currency

      key = [ from_currency, on_date ]
      @rates[key] = rate_for(from_currency, on_date) unless @rates.key?(key)
      rate = @rates[key]
      rate && Money.new(amount * rate, currency)
    end

    def rate_for(from_currency, on_date)
      Money.new(1, from_currency).exchange_to(currency, date: on_date).amount
    rescue Money::ConversionError
      nil
    end
end
