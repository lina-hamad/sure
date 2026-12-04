require "test_helper"

class Zakat::AssessmentTest < ActiveSupport::TestCase
  include ZakatTestHelper

  setup do
    @user = users(:empty)
    @quote = gold_quote_for_nisab(@user, 7000)
  end

  test "charges 2.5% of cash at or above the nisab" do
    create_zakat_account(Depository.new, balance: 10_000)

    assert_equal Money.new(250, "USD"), assessment.zakat_due(@quote)
  end

  test "charges nothing below the nisab" do
    create_zakat_account(Depository.new, balance: 6500)

    assert_equal Money.new(0, "USD"), assessment.zakat_due(@quote)
  end

  test "deducts only the part of a loan that is due now" do
    create_zakat_account(Depository.new, balance: 12_000)
    loan = create_zakat_account(Loan.new, balance: 21_000)
    classify(loan, "debt_due", due_amount: 1000)

    assert_equal Money.new(1000, "USD"), assessment.deductible_debts
    assert_equal Money.new(275, "USD"), assessment.zakat_due(@quote)
  end

  test "deducts a whole credit card balance by default" do
    create_zakat_account(Depository.new, balance: 12_000)
    create_zakat_account(CreditCard.new, balance: 2000)

    assert_equal Money.new(10_000, "USD"), assessment.net_base
  end

  test "leaves a loan out and flags it until the due amount is known" do
    create_zakat_account(Depository.new, balance: 12_000)
    create_zakat_account(Loan.new, balance: 5000)

    assert_equal Money.new(12_000, "USD"), assessment.net_base
    assert assessment.incomplete?
  end

  test "does not guess about property or ordinary investments" do
    create_zakat_account(Property.new, balance: 300_000)
    create_zakat_account(Investment.new, balance: 50_000, subtype: "brokerage")

    result = assessment

    assert_equal %i[needs_info needs_info], result.lines.map(&:status)
    assert_equal Money.new(0, "USD"), result.net_base
  end

  test "counts a property held for sale and exempts a home" do
    for_sale = create_zakat_account(Property.new, balance: 80_000)
    home = create_zakat_account(Property.new, balance: 200_000)
    classify(for_sale, "trade_goods")
    classify(home, "personal_use")

    assert_equal Money.new(80_000, "USD"), assessment.zakatable_total
  end

  test "counts the zakatable share of long-term shares" do
    shares = create_zakat_account(Investment.new, balance: 50_000, subtype: "brokerage")
    classify(shares, "long_term", zakatable_percentage: 40)

    assert_equal Money.new(20_000, "USD"), assessment.zakatable_total
  end

  test "marks retirement accounts as not supported" do
    create_zakat_account(Investment.new, balance: 50_000, subtype: "401k")

    assert_equal [ :not_supported ], assessment.lines.map(&:status)
  end

  test "reads balances at the assessment date and follows later corrections" do
    account = create_zakat_account(Depository.new, balance: 500)
    past = 40.days.ago.to_date
    row = record_balance(account, date: past - 10, amount: 9000)
    record_balance(account, date: Date.current, amount: 500)

    assert_equal Money.new(9000, "USD"), assessment(date: past).net_base

    row.update!(start_cash_balance: 9500, balance: 9500)

    assert_equal Money.new(9500, "USD"), assessment(date: past).net_base
  end

  test "counts nothing for a date before the account has records" do
    create_zakat_account(Depository.new, balance: 9000)

    line = assessment(date: 1.year.ago.to_date).lines.sole

    assert_not line.recorded
    assert_equal :no_history, line.status
    assert_equal Money.new(0, "USD"), line.counted
  end

  test "converts other currencies at the assessment date" do
    create_zakat_account(Depository.new, balance: 1000, currency: "EUR")
    ExchangeRate.create!(from_currency: "EUR", to_currency: "USD", date: Date.current, rate: 1.2)

    assert_equal Money.new(1200, "USD"), assessment.zakatable_total
  end

  test "flags a balance that cannot be converted" do
    create_zakat_account(Depository.new, balance: 1000, currency: "EUR")
    Money.any_instance.stubs(:exchange_to).raises(Money::ConversionError.new(from_currency: "EUR", to_currency: "USD", date: Date.current))

    result = assessment

    assert_equal [ :missing_rate ], result.lines.map(&:status)
    assert result.incomplete?
  end

  test "ignores accounts the user does not own, even when shared with them" do
    family_member = users(:family_member)
    theirs = create_zakat_account(Depository.new, balance: 9000, user: users(:family_admin))
    theirs.share_with!(family_member, permission: "full_control")

    lines = Zakat::Assessment.new(user: family_member).lines

    assert_not_includes lines.map(&:account), theirs
  end

  test "has no amount due when the nisab is unknown" do
    create_zakat_account(Depository.new, balance: 10_000)

    assert_nil assessment.zakat_due(nil)
  end

  private
    def assessment(date: Date.current)
      Zakat::Assessment.new(user: @user, date: date)
    end

    def classify(account, category, **attributes)
      Zakat::Classification.create!(user: account.owner, account: account, category: category, **attributes)
    end
end
