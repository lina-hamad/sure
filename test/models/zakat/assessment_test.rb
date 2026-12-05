require "test_helper"

# Golden cases for the zakat engine. Prices are chosen so the nisab is easy to
# read: gold 10/g -> 850, silver 1/g -> 595, average -> 722.5.
class Zakat::AssessmentTest < ActiveSupport::TestCase
  include BalanceTestHelper, EntriesTestHelper

  setup do
    @family = Family.create!(name: "Zakat family", currency: "USD")
    @user = @family.users.create!(email: "zakat@example.com", password: user_password_test, first_name: "Z", last_name: "K", role: "admin")
    @profile = @user.build_zakat_profile(gold_price_per_gram: 10, silver_price_per_gram: 1, nisab_basis: "gold")
    @today = Date.current
    @hawl_start = @today - 354
  end

  test "cash above the nisab for a full year owes 2.5 percent" do
    cash = account!(Depository.new(subtype: "checking"))
    create_balance(account: cash, date: @hawl_start, balance: 1000)
    create_balance(account: cash, date: @today, balance: 2000)

    assessment = assess

    assert assessment.hawl_complete?
    assert_equal 2000, assessment.snapshot.base.amount
    assert_equal 50, assessment.zakat_due.amount
    assert_equal "cash", assessment.snapshot.lines.first.category.key
  end

  test "no zakat when the wealth was below the nisab at the start of the year" do
    cash = account!(Depository.new(subtype: "savings"))
    create_balance(account: cash, date: @hawl_start, balance: 500)
    create_balance(account: cash, date: @today, balance: 5000)

    assessment = assess

    assert assessment.snapshot.meets_nisab?
    assert_not assessment.hawl_start_snapshot.meets_nisab?
    assert_equal 0, assessment.zakat_due.amount
  end

  test "a dip below the nisab during the year does not break it (Q18)" do
    cash = account!(Depository.new(subtype: "checking"))
    create_balance(account: cash, date: @hawl_start, balance: 1000)
    create_balance(account: cash, date: @today - 100, balance: 10)
    create_balance(account: cash, date: @today, balance: 1000)

    assert_equal 25, assess.zakat_due.amount
  end

  test "debts are not deducted by default and deducted in full when chosen (Q2)" do
    cash = account!(Depository.new(subtype: "checking"))
    loan = account!(Loan.new)
    [ @hawl_start, @today ].each do |date|
      create_balance(account: cash, date: date, balance: 4000)
      create_balance(account: loan, date: date, balance: 1000)
    end

    assert_equal 100, assess.zakat_due.amount

    @profile.debt_deduction = "full"
    assessment = assess
    assert_equal 1000, assessment.snapshot.debts_deducted.amount
    assert_equal 75, assessment.zakat_due.amount
  end

  test "nisab follows the chosen basis, with the average as the default" do
    assert_equal 850, @profile.nisab
    @profile.nisab_basis = "silver"
    assert_equal 595, @profile.nisab
    assert_equal "average", ZakatProfile.new.nisab_basis
    @profile.nisab_basis = "average"
    assert_equal BigDecimal("722.5"), @profile.nisab
  end

  test "the gregorian year uses 2.577 percent over 365 days" do
    @profile.calendar = "gregorian"
    cash = account!(Depository.new(subtype: "checking"))
    create_balance(account: cash, date: @today - 365, balance: 10_000)
    create_balance(account: cash, date: @today, balance: 10_000)

    assessment = assess
    assert_equal @today - 365, assessment.hawl_start_date
    assert_equal BigDecimal("257.7"), assessment.zakat_due.amount
  end

  test "long-term shares: cash always counts, holdings depend on whether the company pays (Q5, F1)" do
    brokerage = account!(Investment.new(subtype: "brokerage"))
    [ @hawl_start, @today ].each { |date| create_balance(account: brokerage, date: date, balance: 10_000, cash_balance: 2_000) }

    line = assess.snapshot.lines.first
    assert_equal "shares", line.category.key
    assert line.estimated
    assert_equal 4_000, line.counted.amount # 2,000 cash + 25% of 8,000

    setting = brokerage.create_zakat_account_setting!(company_pays_zakat: "yes")
    assert_equal 2_000, assess.snapshot.lines.first.counted.amount

    setting.update!(company_pays_zakat: "no", zakatable_percent: 40)
    line = assess.snapshot.lines.first
    assert_not line.estimated
    assert_equal 5_200, line.counted.amount
  end

  test "trade goods count at market value, the user can reclassify an account" do
    land = account!(Property.new(subtype: "plot"))
    [ @hawl_start, @today ].each { |date| create_balance(account: land, date: date, balance: 40_000) }

    assert_equal 0, assess.zakat_due.amount

    land.create_zakat_account_setting!(category: "trade")
    assert_equal 1_000, assess.zakat_due.amount
  end

  test "retirement, personal use and unknown assets do not count" do
    ira = account!(Investment.new(subtype: "roth_ira"))
    car = account!(Vehicle.new)
    other = account!(OtherAsset.new)
    [ ira, car, other ].each { |account| create_balance(account: account, date: @today, balance: 5_000) }

    lines = assess.snapshot.lines.index_by { |line| line.account.id }
    assert_equal "retirement", lines[ira.id].category.key
    assert_equal "personal_use", lines[car.id].category.key
    assert_equal "unclassified", lines[other.id].category.key
    assert lines.values.all? { |line| line.counted.zero? }
    assert_includes assess.notices, "unclassified"
  end

  test "worn jewelry follows the user's setting (Q10)" do
    jewelry = account!(OtherAsset.new)
    jewelry.create_zakat_account_setting!(category: "jewelry")
    [ @hawl_start, @today ].each { |date| create_balance(account: jewelry, date: date, balance: 2_000) }

    assert_equal 0, assess.zakat_due.amount
    @profile.jewelry_wear_zakatable = true
    assert_equal 50, assess.zakat_due.amount
  end

  test "foreign currency balances are converted at the rate of each day" do
    euros = account!(Depository.new(subtype: "checking"), currency: "EUR")
    ExchangeRate.create!(from_currency: "EUR", to_currency: "USD", date: @hawl_start, rate: 1.0)
    ExchangeRate.create!(from_currency: "EUR", to_currency: "USD", date: @today, rate: 2.0)
    create_balance(account: euros, date: @hawl_start, balance: 1_000)
    create_balance(account: euros, date: @today, balance: 1_000)

    assessment = assess
    assert_equal 1_000, assessment.hawl_start_snapshot.base.amount
    assert_equal 2_000, assessment.snapshot.base.amount
  end

  test "accounts the user does not include in their finances are left out" do
    other_user = @family.users.create!(email: "other@example.com", password: user_password_test, first_name: "O", last_name: "U", role: "member")
    theirs = account!(Depository.new(subtype: "checking"), owner: other_user)
    create_balance(account: theirs, date: @today, balance: 9_000)

    assert_empty assess.accounts
  end

  test "a backdated record changes the hawl and the zakat once balances rebuild" do
    cash = account!(Depository.new(subtype: "checking"), balance: 0)
    create_valuation(account: cash, date: @today - 400, amount: 500, kind: "opening_anchor")
    create_transaction(account: cash, date: @today - 10, amount: -1_500, currency: "USD")
    rebuild_balances(cash)

    assessment = assess
    assert_equal 500, assessment.hawl_start_snapshot.base.amount
    assert_equal 0, assessment.zakat_due.amount

    create_transaction(account: cash, date: @today - 380, amount: -1_000, currency: "USD")
    rebuild_balances(cash)

    assessment = assess
    assert_equal 1_500, assessment.hawl_start_snapshot.base.amount
    assert_equal 3_000, assessment.snapshot.base.amount
    assert_equal 75, assessment.zakat_due.amount
  end

  test "the monthly breakdown ends on the zakat date and shows twelve months" do
    cash = account!(Depository.new(subtype: "checking"))
    create_balance(account: cash, date: @today - 400, balance: 1_000)

    monthly = assess.monthly
    assert_equal 12, monthly.size
    assert_equal @today, monthly.last.date
    assert monthly.all?(&:meets_nisab?)
    assert_equal 25, monthly.last.zakat_if_due.amount
  end

  private
    def assess
      Zakat::Assessment.new(@user, profile: @profile)
    end

    def account!(accountable, currency: "USD", owner: @user, balance: 0)
      @family.accounts.create!(name: accountable.class.name, currency: currency, balance: balance, accountable: accountable, owner: owner)
    end

    def rebuild_balances(account)
      account.balances.delete_all
      Balance::Materializer.new(account.reload, strategy: :forward).materialize_balances
    end
end
