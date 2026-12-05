require "test_helper"

# The zakat demo family is the live demo's script: these are the numbers the
# demo shows, worked out by hand in docs/zakat/demo.md.
class Demo::ZakatGeneratorTest < ActiveSupport::TestCase
  setup do
    Security.any_instance.stubs(:import_provider_prices)
    @family = Demo::ZakatGenerator.new.generate!
    @amina = User.find_by!(email: Demo::ZakatGenerator::EMAIL)
    @omar = User.find_by!(email: Demo::ZakatGenerator::MEMBER_EMAIL)
  end

  test "covers every zakat category" do
    keys = Zakat::Assessment.new(@amina, profile: @amina.zakat_profile).snapshot.lines.map { |line| line.category.key }.uniq

    assert_equal Zakat::Category.keys.sort, keys.sort
  end

  test "Amina owes 2.5 percent of 132,840" do
    assessment = Zakat::Assessment.new(@amina, profile: @amina.zakat_profile)
    lines = assessment.snapshot.lines.index_by { |line| line.account.name }

    assert_equal 4_500, lines["أسهم طويلة الأجل (لا أعرف إن كانت الشركة تزكّي)"].counted.amount
    assert_equal 2_000, lines["أسهم شركة تزكّي عني"].counted.amount
    assert_equal 5_000, lines["صندوق نسبته الزكوية 30٪"].counted.amount
    assert_equal 12_000, lines["محفظة مضاربة"].counted.amount
    assert_equal 3_240, lines["حساب باليورو"].counted.amount

    assert_equal 132_840, assessment.snapshot.base.amount
    assert assessment.hawl_complete?
    assert_equal 3_321, assessment.zakat_due.amount
  end

  test "deducting debts in full leaves nothing to pay" do
    @amina.zakat_profile.update!(debt_deduction: "full")

    assert_equal 0, Zakat::Assessment.new(@amina, profile: @amina.zakat_profile).zakat_due.amount
  end

  test "Omar has reached the nisab but not yet for a full year" do
    assessment = Zakat::Assessment.new(@omar, profile: @omar.zakat_profile)

    assert assessment.snapshot.meets_nisab?
    assert_not assessment.hawl_complete?
    assert_equal 0, assessment.zakat_due.amount
  end

  test "running it again replaces the family" do
    Demo::ZakatGenerator.new.generate!

    assert_equal 1, User.where(email: Demo::ZakatGenerator::EMAIL).count
    assert_not Family.exists?(@family.id)
  end
end
