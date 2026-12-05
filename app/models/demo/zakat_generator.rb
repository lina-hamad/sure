# A demo family that walks through every zakat case Sure handles, with
# 14 months of history so the hawl is checked on real balances. Run it with
# `bin/rails demo_data:zakat`; running it again replaces the family.
# The cases are listed in docs/zakat/demo.md.
class Demo::ZakatGenerator
  EMAIL = "zakat@example.com".freeze
  MEMBER_EMAIL = "zakat-member@example.com".freeze
  PASSWORD = "Password1!".freeze

  GOLD_PRICE = 130
  SILVER_PRICE = 1.6
  EUR_TO_USD = 1.08

  attr_reader :family, :admin, :member

  def initialize(today: Date.current)
    @today = today
    @start = today - 420
  end

  def generate!
    ActiveRecord::Base.transaction do
      remove_previous!
      create_family!
      create_exchange_rates!
      create_accounts!
      create_profiles!
    end

    family.accounts.each { |account| Sync.create!(syncable: account).perform }
    family
  end

  private
    attr_reader :today, :start

    def remove_previous!
      User.where(email: [ EMAIL, MEMBER_EMAIL ]).includes(:family).filter_map(&:family).uniq.each(&:destroy!)
    end

    def create_family!
      @family = Family.create!(name: "Zakat demo", currency: "USD", locale: "ar", country: "JO", timezone: "Asia/Amman", date_format: "%d-%m-%Y")
      @admin = family.users.create!(email: EMAIL, password: PASSWORD, first_name: "Amina", last_name: "Zakat", role: "admin", locale: "ar", onboarded_at: Time.current)
      @member = family.users.create!(email: MEMBER_EMAIL, password: PASSWORD, first_name: "Omar", last_name: "Zakat", role: "member", locale: "ar", onboarded_at: Time.current)
    end

    def create_exchange_rates!
      rows = (start..today).map do |date|
        { from_currency: "EUR", to_currency: "USD", date: date, rate: EUR_TO_USD, created_at: Time.current, updated_at: Time.current }
      end
      ExchangeRate.upsert_all(rows, unique_by: %i[from_currency to_currency date])
    end

    def create_profiles!
      [ admin, member ].each do |user|
        user.create_zakat_profile!(gold_price_per_gram: GOLD_PRICE, silver_price_per_gram: SILVER_PRICE)
      end
    end

    def create_accounts!
      cash_accounts!
      investment_accounts!
      other_assets!
      property_and_vehicles!
      debts!
      member_accounts!
    end

    # Cash (R19, R20, Q11) and the cases that look like cash but are not.
    def cash_accounts!
      checking = account!("الحساب الجاري", Depository.new(subtype: "checking"), 8_000)
      monthly(checking) do |month|
        transaction!(checking, -2_500, "راتب", month)
        transaction!(checking, 1_800, "مصاريف البيت", month + 14)
      end

      account!("نقد في البيت", Depository.new(subtype: "cash"), 1_500)
      account!("توفير للزواج", Depository.new(subtype: "savings"), 5_000)
      account!("حساب باليورو", Depository.new(subtype: "checking"), 3_000, currency: "EUR")
      account!("وديعة لأجل", Depository.new(subtype: "cd"), 10_000)
    end

    # Shares held long term (Q5, Q6, F1), trading (R23), and the investment
    # accounts with no zakat until received (Q8, Q13) or none at all (Q7).
    def investment_accounts!
      security = Security.find_or_create_by!(ticker: "ZKTD") do |s|
        s.name = "Zakat demo company"
        s.country_code = "US"
      end

      unknown = brokerage!("أسهم طويلة الأجل (لا أعرف إن كانت الشركة تزكّي)", security)
      unknown.create_zakat_account_setting!(company_pays_zakat: "unknown")

      pays = brokerage!("أسهم شركة تزكّي عني", security)
      pays.create_zakat_account_setting!(company_pays_zakat: "yes")

      known = brokerage!("صندوق نسبته الزكوية 30٪", security)
      known.create_zakat_account_setting!(company_pays_zakat: "no", zakatable_percent: 30)

      trading = brokerage!("محفظة مضاربة", security)
      trading.create_zakat_account_setting!(category: "trade")

      account!("تقاعد 401k", Investment.new(subtype: "401k"), 25_000)
      account!("صندوق ذهب ETF", Investment.new(subtype: "gold_etf"), 4_000)
      account!("سندات شركات", Investment.new(subtype: "corporate_bond"), 6_000)
      account!("تأمين على الحياة", Investment.new(subtype: "life_insurance"), 12_000)
      account!("محفظة بيتكوين", Crypto.new(subtype: "wallet"), 4_000)
    end

    # 2,000 cash and 100 shares bought at 100 (10,000 market value).
    def brokerage!(name, security)
      account = account!(name, Investment.new(subtype: "brokerage"), 12_000)
      trade!(account, security, 100, 100, start + 10)
      account
    end

    # Other assets, classified by the user (Sure cannot guess them).
    def other_assets!
      {
        "سبائك ذهب للادخار" => [ 6_500, "gold_silver" ],
        "حلي ذهب للبس" => [ 3_000, "jewelry" ],
        "بضاعة المحل" => [ 9_000, "trade" ],
        "دين لي على صديق" => [ 2_000, "receivable" ],
        "تأمين إيجار محجوز" => [ 1_200, "restricted" ],
        "حصة من إرث لم يُقسم" => [ 15_000, "inheritance" ],
        "لوحة فنية" => [ 800, nil ]
      }.each do |name, (value, category)|
        account = account!(name, OtherAsset.new, value)
        account.create_zakat_account_setting!(category: category) if category
      end
    end

    # Personal use (R32, R35, R37), rented (R33) and offered for sale (R34, R38).
    def property_and_vehicles!
      account!("بيت السكن", Property.new(subtype: "single_family_home"), 250_000)
      account!("شقة مؤجّرة", Property.new(subtype: "investment_property"), 120_000)
      account!("أرض مدّخرة", Property.new(subtype: "plot"), 30_000)
      account!("أرض معروضة للبيع", Property.new(subtype: "plot"), 40_000).create_zakat_account_setting!(category: "trade")
      account!("سيارة العائلة", Vehicle.new, 15_000)
      account!("سيارة معروضة للبيع", Vehicle.new, 8_000).create_zakat_account_setting!(category: "trade")
    end

    # Debts (Q2): not deducted by default; switch the setting to deduct them.
    def debts!
      account!("قرض السكن", Loan.new(subtype: "mortgage"), 180_000)
      account!("بطاقة ائتمان", CreditCard.new, 1_200)
    end

    # Omar's own account (shared read-only with Amina), and a joint account.
    # His wealth only reached the nisab this year, so his zakat is not due yet.
    def member_accounts!
      own = account!("حساب عمر", Depository.new(subtype: "checking"), 6_000, owner: member, opened_on: today - 200)
      own.account_shares.create!(user: admin, permission: "read_only", include_in_finances: true)

      joint = account!("حساب مشترك", Depository.new(subtype: "savings"), 2_500)
      joint.account_shares.create!(user: member, permission: "full_control", include_in_finances: true)
    end

    def account!(name, accountable, opening, currency: "USD", owner: admin, opened_on: start)
      account = family.accounts.create!(name: name, currency: currency, balance: opening, accountable: accountable, owner: owner)
      account.entries.create!(
        entryable: Valuation.new(kind: "opening_anchor"),
        amount: opening,
        name: Valuation.build_opening_anchor_name(account.accountable_type),
        currency: currency,
        date: opened_on
      )
      account
    end

    def monthly(account)
      date = start.next_month.beginning_of_month
      while date <= today
        yield date
        date = date.next_month
      end
    end

    def transaction!(account, amount, name, date)
      return if date > today

      account.entries.create!(entryable: Transaction.new, amount: amount, name: name, currency: account.currency, date: date)
    end

    def trade!(account, security, qty, price, date)
      account.entries.create!(
        entryable: Trade.new(security: security, qty: qty, price: price, currency: account.currency),
        amount: qty * price, # a buy: cash out of the account, into holdings
        name: "شراء أسهم",
        currency: account.currency,
        date: date
      )
    end
end
