require "test_helper"

class Zakat::AssetsOverviewTest < ActiveSupport::TestCase
  include ZakatTestHelper

  setup do
    @user = users(:family_admin)
    @user.owned_accounts.update_all(status: "disabled")
    @profile = Zakat::Profile.new(user: @user)
  end

  test "groups checking, savings and cash at home under Cash & Savings" do
    checking = create_zakat_account(Depository.new, balance: 5_000, subtype: "checking")
    savings = create_zakat_account(Depository.new, balance: 3_000, subtype: "savings")
    deposit = create_zakat_account(Depository.new, balance: 9_000, subtype: "cd")
    car = create_zakat_account(Vehicle.new, balance: 12_000)

    overview = overview_now

    assert_equal [ checking, savings ].map(&:id).sort, overview.cash_group.rows.map { |row| row.account.id }.sort
    assert_equal [ deposit, car ].map(&:id).sort, overview.other_group.rows.map { |row| row.account.id }.sort
    assert_equal Money.new(8_000, "USD"), overview.cash_group.total("USD")
    assert_equal Money.new(8_000, "USD"), overview.cash_group.counted("USD")
  end

  test "counts an overdrawn account as zero, in the totals too" do
    create_zakat_account(Depository.new, balance: 5_000, subtype: "checking")
    create_zakat_account(Depository.new, balance: -2_000, subtype: "savings")

    overview = overview_now

    assert_equal Money.new(5_000, "USD"), overview.total_assets
    assert overview.cash_group.rows.any?(&:overdrawn?)
    assert_equal Money.new(5_000, "USD"), overview.cash_group.counted("USD")
  end

  test "converts foreign cash to the family currency" do
    create_zakat_account(Depository.new, balance: 1_000, subtype: "checking", currency: "EUR")
    ExchangeRate.create!(from_currency: "EUR", to_currency: "USD", date: Date.current, rate: 1.1)

    assert_equal Money.new(1_100, "USD"), overview_now.total_assets
  end

  test "keeps debts apart and follows the debt choice" do
    create_zakat_account(Depository.new, balance: 5_000, subtype: "checking")
    create_zakat_account(Loan.new, balance: 2_000)

    overview = overview_now

    assert_equal 1, overview.liability_rows.size
    assert_equal Money.new(2_000, "USD"), overview.total_liabilities
    assert_not overview.deduct_debts?
  end

  private
    def overview_now
      Zakat::AssetsOverview.new(Zakat::Assessment.new(user: @user, date: Date.current, profile: @profile))
    end
end
