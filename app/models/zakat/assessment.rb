# A user's Zakat position on one date, in the family currency, read from the
# stored daily balances. Nothing is persisted, so edits and imports show up as
# soon as the account balances are recalculated.
#
# Only accounts the user owns are assessed: Zakat is a personal duty, and an
# account shared with someone is not their wealth.
class Zakat::Assessment
  # status: :zakatable, :exempt, :debt_deducted, :debt_ignored, :excluded_by_user, :already_paid,
  # :needs_info, :fiqh_review, :not_supported, :no_history or :missing_rate
  Line = Data.define(:account, :category, :classification, :status, :balance, :counted, :recorded)

  # Statuses that leave an account out until something is completed. While any
  # remains, the result is not final.
  PENDING = %i[needs_info fiqh_review no_history missing_rate].freeze

  PROPERTY_STATUSES = {
    trade_asset: :zakatable,
    non_zakatable: :exempt,
    non_zakatable_property: :exempt,
    non_trade_property: :exempt,
    requires_information: :needs_info,
    requires_fiqh_review: :fiqh_review
  }.freeze

  # Categories the user should be warned about, whatever they count for.
  NOTICES = {
    interest: %w[bond time_deposit],
    life_insurance: %w[life_insurance],
    company_zakat: %w[long_term]
  }.freeze

  attr_reader :user, :date, :currency, :profile

  def initialize(user:, date: Date.current, profile: nil, accounts: nil, classifications: nil)
    @user = user
    @date = date
    @currency = user.family.currency
    @profile = profile || user.zakat_profile || Zakat::Profile.new
    @accounts = accounts
    @classifications = classifications
  end

  def lines
    @lines ||= accounts.map { |account| build_line(account) }
  end

  def zakatable_total
    total_for(:zakatable)
  end

  def deductible_debts
    total_for(:debt_deducted)
  end

  def net_base
    [ zakatable_total - deductible_debts, zero ].max
  end

  # Accounts that could change the result once the user completes them or an
  # exchange rate becomes available.
  def pending_lines
    lines.select { |line| line.status.in?(PENDING) }
  end

  def incomplete?
    pending_lines.any?
  end

  def notices
    NOTICES.select { |_, categories| lines.any? { |line| line.category.in?(categories) } }.keys
  end

  def nisab(quote)
    quote && quote.per_gram * Zakat::NISAB_GRAMS.fetch(quote.metal)
  end

  # nil when the nisab is unknown.
  def zakat_due(quote)
    threshold = nisab(quote)
    return nil unless threshold

    net_base >= threshold ? net_base * profile.rate : zero
  end

  def accounts
    @accounts ||= user.owned_accounts.where(family_id: user.family_id).visible.alphabetically.includes(:accountable).to_a
  end

  def classifications
    @classifications ||= Zakat::Classification.where(user: user).index_by(&:account_id)
  end

  private
    def zero
      Money.new(0, currency)
    end

    def total_for(status)
      lines.select { |line| line.status == status }.sum(zero, &:counted)
    end

    def build_line(account)
      classification = classifications[account.id]
      category = classification&.category || Zakat::Classification.default_category_for(account)
      amount, recorded, cash = balance_on_date(account)
      balance = Money.new(amount, account.currency)
      status, counted_amount = evaluate(account, category, amount, cash)
      if property_facts?(account, classification)
        # A property is decided only from its facts, with no percentage or toggle.
        result = Zakat::PropertyClassifier.new(classification).call
        status = PROPERTY_STATUSES.fetch(result.status)
        counted_amount = status == :zakatable ? [ amount, 0 ].max : 0
      elsif !account.liability?
        status, counted_amount = apply_asset_type(classification, category, status, counted_amount, amount)
        status, counted_amount = apply_user_choices(classification, status, counted_amount)
      end
      # Without a record the balance is unknown, not zero.
      status = :no_history if !recorded && status.in?(%i[zakatable debt_deducted])
      counted = zero

      if counted_amount.positive?
        begin
          counted = metal_value(classification) || Money.new(counted_amount, account.currency).exchange_to(currency, date: date)
          counted *= zakatable_share(classification)
        rescue Money::ConversionError
          status = :missing_rate
        end
      end

      Line.new(account: account, category: category, classification: classification, status: status,
               balance: balance, counted: counted, recorded: recorded)
    end

    # Returns the status and the amount, in account currency, that it applies to.
    def evaluate(account, category, amount, cash)
      # An overdrawn or overpaid account holds nothing to count.
      positive = [ amount, 0 ].max

      # The user's choice, as the consultant asked: no debts deducted, or all of
      # them in full.
      if account.liability?
        return profile.deduct_debts? ? [ :debt_deducted, positive ] : [ :debt_ignored, 0 ]
      end

      case category
      when "not_supported" then [ :not_supported, 0 ]
      when "long_term" then evaluate_long_term(cash)
      when "jewelry_worn" then profile.include_worn_jewelry? ? [ :zakatable, positive ] : [ :exempt, 0 ]
      when *Zakat::Classification::ZAKATABLE then [ :zakatable, positive ]
      when *Zakat::Classification::EXEMPT then [ :exempt, 0 ]
      else [ :needs_info, 0 ]
      end
    end

    def property_facts?(account, classification)
      account.accountable_type == "Property" && classification&.asset_type.present?
    end

    # A type chosen on the account form decides by its percentage: the type's
    # default (from the approved rulings) unless the user changed it. Worn
    # jewelry keeps its own rule, and long-term shares (no percentage) keep theirs.
    def apply_asset_type(classification, category, status, amount, balance_amount)
      type = classification&.type
      return [ status, amount ] if type.nil? || type.percent.nil? || category == "jewelry_worn"

      classification.zakatable_share.positive? ? [ :zakatable, [ balance_amount, 0 ].max ] : [ :exempt, 0 ]
    end

    # The user's own answers on the account form: leave it out, or its Zakat is
    # already paid for this year (so it is not counted twice).
    def apply_user_choices(classification, status, amount)
      return [ status, amount ] unless classification
      return [ :excluded_by_user, 0 ] unless classification.include_in_zakat
      return [ :already_paid, 0 ] if classification.already_paid

      [ status, amount ]
    end

    # Gold or silver entered by weight is valued at its pure grams times the gram
    # price of that date, so each date (and each earlier year) uses its own price.
    # Without a price it falls back to the account's value.
    def metal_value(classification)
      grams = classification&.pure_grams
      return unless grams

      quote = metal_quote(classification.metal)
      quote && quote.per_gram * grams
    end

    def metal_quote(metal)
      @metal_quotes ||= {}
      return @metal_quotes[metal] if @metal_quotes.key?(metal)

      @metal_quotes[metal] = Zakat::MetalPrice.quote(date: date, currency: currency, profile: Zakat::Profile.new(nisab_metal: metal))
    end

    def zakatable_share(classification)
      classification ? classification.zakatable_share : 1
    end

    # The holdings' Zakat is on the company or fund, but cash waiting uninvested
    # in the account is the holder's money and counts (agreed point 24).
    def evaluate_long_term(cash)
      uninvested = [ cash, 0 ].max
      uninvested.positive? ? [ :zakatable, uninvested ] : [ :exempt, 0 ]
    end

    # [amount, recorded, cash]. recorded is false when there is no balance
    # history on or before the date. cash is the part not held in securities.
    def balance_on_date(account)
      row = balance_rows[[ account.id, account.currency ]]
      return [ row.end_balance, true, row.end_cash_balance ] if row
      return [ account.balance || 0, true, account.cash_balance || 0 ] if date >= Date.current

      [ 0, false, 0 ]
    end

    def balance_rows
      @balance_rows ||= Balance
        .where(account_id: accounts.map(&:id))
        .where(date: ..date)
        .select("DISTINCT ON (balances.account_id, balances.currency) balances.*")
        .order(:account_id, :currency, date: :desc)
        .index_by { |row| [ row.account_id, row.currency ] }
    end
end
