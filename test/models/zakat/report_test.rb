require "test_helper"

class Zakat::ReportTest < ActiveSupport::TestCase
  include ZakatTestHelper

  setup do
    @user = users(:family_admin)
    @user.owned_accounts.update_all(status: "disabled")
    @account = create_zakat_account(Depository.new, balance: 20_000)
    @profile = profile_with_nisab(@user, 8_500)
    @profile.last_paid_on = Date.current - 354
  end

  test "is due when the year began and ended at or above the nisab" do
    record_balance(@account, date: Date.current - 354, amount: 10_000)
    record_balance(@account, date: Date.current - 100, amount: 100)
    record_balance(@account, date: Date.current, amount: 20_000)

    assert_equal Money.new(500, "USD"), report.zakat_due
  end

  test "is not due when the year began below the nisab" do
    record_balance(@account, date: Date.current - 354, amount: 1_000)
    record_balance(@account, date: Date.current, amount: 20_000)

    assert report.below_nisab_at_start?
    assert_equal Money.new(0, "USD"), report.zakat_due
  end

  test "applies the Gregorian rate" do
    @profile.calendar = "gregorian"
    @profile.last_paid_on = Date.current - 365
    record_balance(@account, date: Date.current - 365, amount: 20_000)

    assert_equal Money.new(BigDecimal("515.4"), "USD"), report.zakat_due
  end

  private
    def report
      Zakat::Report.new(user: User.find(@user.id), profile: @profile)
    end
end
