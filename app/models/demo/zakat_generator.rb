# A demo family that walks through the Zakat cases, with over two lunar years of
# balances so both the current year and an unpaid earlier one can be shown. Run it with
# `bin/rails demo_data:zakat`; running it again replaces the family.
# The figures it produces are listed in docs/zakat-demo.md.
class Demo::ZakatGenerator
  EMAIL = "zakat@example.com".freeze
  MEMBER_EMAIL = "zakat-member@example.com".freeze
  PASSWORD = "Password1!".freeze

  GOLD_PRICE = 130
  EUR_TO_USD = BigDecimal("1.08")

  attr_reader :family

  def initialize(today: Date.current)
    @today = today
    @start = today - 780
    @activity_start = today - 420
  end

  def generate!
    # The accounts have a published password.
    raise "The Zakat demo family is not for production" if Rails.env.production?

    ActiveRecord::Base.transaction do
      remove_previous!
      create_family!
      create_exchange_rates!
      create_accounts!
      create_profiles!
    end

    family.accounts.reload.each { |account| Balance::Materializer.new(account, strategy: :forward).materialize_balances }
    family
  end

  private
    attr_reader :today, :start, :activity_start, :admin, :member

    def remove_previous!
      User.where(email: [ EMAIL, MEMBER_EMAIL ]).includes(:family).filter_map(&:family).uniq.each(&:destroy!)
    end

    def create_family!
      @family = Family.create!(name: "Zakat demo", currency: "USD", locale: "en", country: "JO", timezone: "Asia/Amman", date_format: "%d-%m-%Y")
      @admin = create_user!(EMAIL, "Amina", "admin")
      @member = create_user!(MEMBER_EMAIL, "Omar", "member")
    end

    def create_user!(email, first_name, role)
      family.users.create!(email: email, password: PASSWORD, first_name: first_name, last_name: "Zakat",
                           role: role, locale: "en", onboarded_at: Time.current)
    end

    def create_exchange_rates!
      rows = (start..today).map do |date|
        { from_currency: "EUR", to_currency: "USD", date: date, rate: EUR_TO_USD, created_at: Time.current, updated_at: Time.current }
      end
      ExchangeRate.upsert_all(rows, unique_by: %i[from_currency to_currency date])
    end

    # Both start their year 354 days ago, so it completes today.
    def create_profiles!
      [ admin, member ].each do |user|
        Zakat::Profile.create!(user: user, last_paid_on: today - 354, setup_completed_at: Time.current,
                               manual_gold_price: GOLD_PRICE, manual_gold_price_currency: "USD")
      end
    end

    def create_accounts!
      cash_accounts!
      investment_accounts!
      other_assets!
      property_and_vehicles!
      debts!
      shared_accounts!
    end

    def cash_accounts!
      checking = account!("الحساب الجاري", Depository.new(subtype: "checking"), 8_000)
      (1..13).each do |month|
        transaction!(checking, -2_500, "راتب", activity_start + month * 30)
        transaction!(checking, 1_800, "مصاريف البيت", activity_start + month * 30 + 14)
      end

      account!("نقد في البيت", Depository.new(subtype: "checking"), 1_500)
      account!("توفير للزواج", Depository.new(subtype: "savings"), 5_000)
      account!("حساب باليورو", Depository.new(subtype: "checking"), 3_000, currency: "EUR")
      account!("وديعة لأجل", Depository.new(subtype: "cd"), 10_000)
    end

    def investment_accounts!
      # 100 shares bought at 100: 10,000 held long term, 2,000 cash left uninvested.
      long_term = account!("أسهم طويلة الأجل", Investment.new(subtype: "brokerage"), 12_000, category: "long_term")
      buy_shares!(long_term, 100, 100, start + 10)
      account!("محفظة مضاربة", Investment.new(subtype: "brokerage"), 12_000, category: "trading")
      account!("تقاعد 401k", Investment.new(subtype: "401k"), 25_000)
      account!("صندوق ذهب ETF", Investment.new(subtype: "gold_etf"), 4_000)
      account!("سندات شركات", Investment.new(subtype: "corporate_bond"), 6_000)
      account!("تأمين على الحياة", Investment.new(subtype: "life_insurance"), 12_000)
      account!("محفظة بيتكوين", Crypto.new(subtype: "wallet"), 4_000)
    end

    # The painting is left unanswered, to show what the page asks for.
    def other_assets!
      {
        "سبائك ذهب للادخار" => [ 6_500, "gold_silver" ],
        "حلي ذهب للبس" => [ 3_000, "jewelry_worn" ],
        "بضاعة المحل" => [ 9_000, "trade_goods" ],
        "دين لي على صديق" => [ 2_000, "receivable" ],
        "تأمين إيجار محجوز" => [ 1_200, "guarantee_deposit" ],
        "حصة من إرث لم يُقسم" => [ 15_000, "inheritance_undivided" ],
        "لوحة فنية" => [ 800, nil ]
      }.each { |name, (value, category)| account!(name, OtherAsset.new, value, category: category) }
    end

    def property_and_vehicles!
      account!("بيت السكن", Property.new(subtype: "single_family_home"), 250_000, category: "personal_use")
      account!("شقة مؤجّرة", Property.new(subtype: "investment_property"), 120_000, category: "rental")
      account!("أرض معروضة للبيع", Property.new(subtype: "plot"), 40_000, category: "trade_goods")
      account!("سيارة العائلة", Vehicle.new, 15_000, category: "personal_use")
      account!("سيارة معروضة للبيع", Vehicle.new, 8_000, category: "trade_goods")
    end

    def debts!
      account!("قرض السكن", Loan.new(subtype: "mortgage"), 180_000)
      account!("بطاقة ائتمان", CreditCard.new, 1_200)
    end

    # Omar's wealth was under the nisab when his year began. His account is
    # shared with Amina but is not part of her Zakat; the joint account is hers.
    def shared_accounts!
      own = account!("حساب عمر", Depository.new(subtype: "checking"), 2_500, owner: member)
      transaction!(own, -12_500, "تحويل", today - 200)
      own.account_shares.create!(user: admin, permission: "read_only", include_in_finances: true)

      joint = account!("حساب مشترك", Depository.new(subtype: "savings"), 2_500)
      joint.account_shares.create!(user: member, permission: "full_control", include_in_finances: true)
    end

    def account!(name, accountable, opening, currency: "USD", owner: admin, category: nil)
      account = family.accounts.create!(name: name, currency: currency, balance: opening, accountable: accountable, owner: owner)
      account.entries.create!(
        entryable: Valuation.new(kind: "opening_anchor"),
        amount: opening,
        name: Valuation.build_opening_anchor_name(account.accountable_type),
        currency: currency,
        date: start
      )
      Zakat::Classification.create!(user: owner, account: account, category: category) if category
      account
    end

    # A buy moves cash out of the account and into holdings, so its amount is positive.
    def buy_shares!(account, qty, price, date)
      security = Security.find_or_create_by!(ticker: "ZKTD") do |s|
        s.name = "Zakat demo company"
        s.country_code = "US"
      end

      account.entries.create!(entryable: Trade.new(security: security, qty: qty, price: price, currency: account.currency),
                              amount: qty * price, name: "شراء أسهم", currency: account.currency, date: date)
    end

    # A negative amount is money coming in.
    def transaction!(account, amount, name, date)
      account.entries.create!(entryable: Transaction.new, amount: amount, name: name, currency: account.currency, date: date)
    end
end
