require "test_helper"

class Zakat::TimelineTest < ActiveSupport::TestCase
  include ZakatTestHelper

  setup do
    @user = users(:family_admin)
    @user.owned_accounts.update_all(status: "disabled")
    @account = create_zakat_account(Depository.new, balance: 20_000)
    @profile = profile_with_nisab(@user, 8_500)
    @profile.last_paid_on = Date.current - 354
  end

  test "covers the assessed year every two weeks, ending on its last day" do
    record_balance(@account, date: Date.current - 354, amount: 20_000)

    timeline = report.timeline

    assert_equal Date.current - 354, timeline.points.first.date
    assert_equal Date.current, timeline.points.last.date
    assert_equal 27, timeline.points.size
    assert timeline.points.each_cons(2).all? { |a, b| (b.date - a.date) <= Zakat::Timeline::STEP_DAYS }
  end

  test "agrees with the headline figure on the first and last day" do
    record_balance(@account, date: Date.current - 354, amount: 12_000)
    record_balance(@account, date: Date.current - 1, amount: 20_000)

    timeline = report.timeline

    assert_equal report.start_assessment.net_base, timeline.points.first.net_base
    assert_equal report.assessment.net_base, timeline.points.last.net_base
    assert timeline.above_at_start?
    assert timeline.above_at_end?
  end

  test "reports dips between the first and last day without failing the year" do
    record_balance(@account, date: Date.current - 354, amount: 12_000)
    record_balance(@account, date: Date.current - 200, amount: 1_000)
    record_balance(@account, date: Date.current - 150, amount: 12_000)

    timeline = report.timeline

    assert timeline.dips.any?
    assert timeline.dips.all? { |point| point.date.between?(Date.current - 200, Date.current - 151) }
    assert_equal Money.new(300, "USD"), report.zakat_due
  end

  test "shows a start below the nisab, which is why nothing is due" do
    record_balance(@account, date: Date.current - 354, amount: 1_000)
    record_balance(@account, date: Date.current - 10, amount: 12_000)

    timeline = report.timeline

    assert_not timeline.above_at_start?
    assert timeline.above_at_end?
    assert_equal Money.new(0, "USD"), report.zakat_due
  end

  test "builds the two series Sure's multi-series chart reads" do
    record_balance(@account, date: Date.current - 354, amount: 20_000)

    json = report.timeline.as_json

    assert_equal "USD", json[:currency]
    assert_equal 2, json[:series].size
    assert json[:series].all? { |series| series[:values].size == 27 }
    assert_equal [ 8_500.0 ], json[:series].last[:values].map { |value| value[:value] }.uniq
    assert json[:series].first[:values].all? { |value| value.key?(:date) && value.key?(:label) && value.key?(:short_label) }
  end

  test "shows the year before today when no date is entered" do
    @profile.last_paid_on = nil
    record_balance(@account, date: Date.current - 354, amount: 20_000)

    timeline = report.timeline

    assert_equal Date.current - 354, timeline.start_on
    assert_equal Date.current, timeline.end_on
  end

  test "is unavailable for a user with no balance records, instead of a flat zero" do
    @account.destroy!

    assert_not report.timeline.available?
  end

  test "counts no dips in a year that began below the nisab" do
    record_balance(@account, date: Date.current - 354, amount: 1_000)
    record_balance(@account, date: Date.current - 100, amount: 500)

    assert_empty report.timeline.dips
  end

  test "is unavailable without a metal price" do
    @profile = Zakat::Profile.new(user: @user, last_paid_on: Date.current - 354)
    Zakat::MetalPrice.stubs(:quote).returns(nil)

    assert_not report.timeline.available?
  end

  private
    def report
      @report ||= Zakat::Report.new(user: @user, profile: @profile)
    end
end
