require "test_helper"

class Zakat::PastYearsTest < ActiveSupport::TestCase
  include ZakatTestHelper

  setup do
    @user = users(:family_admin)
    @user.owned_accounts.update_all(status: "disabled")
    @account = create_zakat_account(Depository.new, balance: 20_000)
    @profile = profile_with_nisab(@user, 8_500)
    # Two completed years: one earlier year and the latest.
    @profile.last_paid_on = Date.current - 708
  end

  test "takes earlier unpaid Zakat off before the later year" do
    record_balance(@account, date: Date.current - 708, amount: 20_000)

    assert_equal [ Money.new(500, "USD") ], report.past_years.map(&:due)
    assert_equal Money.new(500, "USD"), report.earlier_unpaid
    assert_equal Money.new(19_500, "USD"), report.net_base
    assert_equal Money.new(BigDecimal("487.5"), "USD"), report.zakat_due
    assert_equal Money.new(BigDecimal("987.5"), "USD"), report.total_due
    assert report.total_final?
  end

  test "shows the total under the opinion that does not deduct it" do
    record_balance(@account, date: Date.current - 708, amount: 20_000)

    assert_equal Money.new(1_000, "USD"), report.total_due(deduct: false)
  end

  test "carries the deduction across several years" do
    @profile.last_paid_on = Date.current - 354 * 3
    record_balance(@account, date: Date.current - 354 * 3, amount: 20_000)

    assert_equal [ Money.new(500, "USD"), Money.new(BigDecimal("487.5"), "USD") ], report.past_years.map(&:due)
    assert_equal Money.new(BigDecimal("1462.8125"), "USD"), report.total_due
  end

  test "owes nothing once earlier unpaid Zakat takes the wealth below the nisab" do
    record_balance(@account, date: Date.current - 708, amount: 8_600)
    record_balance(@account, date: Date.current - 1, amount: 8_600)

    assert report.below_nisab_at_start?
    assert_equal Money.new(0, "USD"), report.zakat_due
    assert_equal Money.new(215, "USD"), report.total_due
    assert_equal Money.new(430, "USD"), report.total_due(deduct: false)
  end

  test "reads each year from the balances of its own dates" do
    record_balance(@account, date: Date.current - 708, amount: 10_000)
    record_balance(@account, date: Date.current - 354, amount: 12_000)
    record_balance(@account, date: Date.current - 1, amount: 20_000)

    assert_equal [ Money.new(300, "USD") ], report.past_years.map(&:due)
    assert_equal Money.new(BigDecimal("792.5"), "USD"), report.total_due
  end

  test "owes nothing for a year that began below the nisab" do
    record_balance(@account, date: Date.current - 708, amount: 1_000)
    record_balance(@account, date: Date.current - 354, amount: 20_000)

    assert_equal [ :below_at_start ], report.past_years.map(&:status)
    assert_equal Money.new(500, "USD"), report.total_due
  end

  test "reports a year without records as unknown instead of zero" do
    record_balance(@account, date: Date.current - 354, amount: 20_000)

    year = report.past_years.sole
    assert_equal :unknown, year.status
    assert_nil year.due
    assert_not report.total_final?
  end

  test "leaves out years beyond the limit and says how many" do
    @profile.last_paid_on = Date.current - 354 * 13
    record_balance(@account, date: Date.current - 354 * 13, amount: 20_000)

    assert_equal Zakat::Report::MAX_PAST_YEARS, report.past_years.size
    assert_equal 2, report.years_left_out
    assert_not report.total_final?
  end

  test "has no earlier years when only one has completed" do
    @profile.last_paid_on = Date.current - 354
    record_balance(@account, date: Date.current - 354, amount: 20_000)

    assert_empty report.past_years
    assert_equal report.zakat_due, report.total_due
  end

  private
    def report
      Zakat::Report.new(user: User.find(@user.id), profile: @profile)
    end
end
