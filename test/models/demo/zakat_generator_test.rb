require "test_helper"

# These are the figures the live demo shows, worked out in docs/zakat-demo.md.
class Demo::ZakatGeneratorTest < ActiveSupport::TestCase
  setup do
    @family = Demo::ZakatGenerator.new.generate!
    @amina = User.find_by!(email: Demo::ZakatGenerator::EMAIL)
    @omar = User.find_by!(email: Demo::ZakatGenerator::MEMBER_EMAIL)
  end

  test "Amina owes 2.5 percent of 112,840 with one account unanswered" do
    report = report_for(@amina)

    assert_equal Money.new(106_940, "USD"), report.start_assessment.net_base
    assert_equal Money.new(112_840, "USD"), report.assessment.net_base
    assert_equal Money.new(2_821, "USD"), report.zakat_due
    assert_equal [ "لوحة فنية" ], report.assessment.pending_lines.map { |line| line.account.name }
  end

  test "deducting debts takes off what is payable now" do
    @amina.zakat_profile.update!(deduct_debts: true)

    assert_equal Money.new(2_766, "USD"), report_for(@amina).zakat_due
  end

  test "Omar owes nothing because the year began below the nisab" do
    report = report_for(@omar)

    assert_equal Money.new(15_000, "USD"), report.assessment.net_base
    assert report.below_nisab_at_start?
    assert_equal Money.new(0, "USD"), report.zakat_due
  end

  test "paying last two lunar years ago leaves one earlier year to add" do
    @amina.zakat_profile.update!(last_paid_on: Date.current - 708)
    report = report_for(@amina)

    assert_equal [ Money.new(BigDecimal("2673.5"), "USD") ], report.past_years.map(&:due)
    assert_equal Money.new(BigDecimal("2754.1625"), "USD"), report.zakat_due
    assert_equal Money.new(BigDecimal("5427.6625"), "USD"), report.total_due
    assert_equal Money.new(BigDecimal("5494.5"), "USD"), report.total_due(deduct: false)
    assert report.past_years.none?(&:incomplete) || report.assessment.incomplete?
  end

  test "running it again replaces the family" do
    Demo::ZakatGenerator.new.generate!

    assert_equal 1, User.where(email: Demo::ZakatGenerator::EMAIL).count
    assert_not Family.exists?(@family.id)
  end

  private
    def report_for(user)
      user = User.find(user.id)
      Zakat::Report.new(user: user, profile: user.zakat_profile)
    end
end
