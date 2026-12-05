require "test_helper"

class Zakat::AssessmentTest < ActiveSupport::TestCase
  include ZakatTestHelper

  setup do
    @user = users(:empty)
    @quote = quote_for_nisab(@user, 7000)
  end

  test "charges 2.5% of cash at or above the nisab" do
    create_zakat_account(Depository.new, balance: 10_000)

    assert_equal Money.new(250, "USD"), assessment.zakat_due(@quote)
  end

  test "charges nothing below the nisab" do
    create_zakat_account(Depository.new, balance: 6500)

    assert_equal Money.new(0, "USD"), assessment.zakat_due(@quote)
  end

  test "measures the nisab in the metal of the quote" do
    create_zakat_account(Depository.new, balance: 6500)
    silver = quote_for_nisab(@user, 595, metal: "silver")

    assert_equal Money.new(595, "USD"), assessment.nisab(silver)
    assert_equal Money.new(162.5, "USD"), assessment.zakat_due(silver)
  end

  test "ignores debts unless the user chooses to deduct them" do
    create_zakat_account(Depository.new, balance: 12_000)
    create_zakat_account(CreditCard.new, balance: 2000)
    create_zakat_account(Loan.new, balance: 5000)

    result = assessment

    assert_equal Money.new(12_000, "USD"), result.net_base
    assert_not result.incomplete?
  end

  test "deducts every debt in full when the user chooses to" do
    create_zakat_account(Depository.new, balance: 12_000)
    create_zakat_account(Loan.new, balance: 5000)
    create_zakat_account(CreditCard.new, balance: 2000)

    result = assessment(profile: deducting_debts)

    assert_equal Money.new(7000, "USD"), result.deductible_debts
    assert_equal Money.new(5000, "USD"), result.net_base
    assert_not result.incomplete?
  end

  test "debts larger than the wealth leave nothing due, never a negative base" do
    create_zakat_account(Depository.new, balance: 12_000)
    create_zakat_account(Loan.new, balance: 21_000)

    result = assessment(profile: deducting_debts)

    assert_equal Money.new(0, "USD"), result.net_base
    assert_equal Money.new(0, "USD"), result.zakat_due(@quote)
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

  test "does not count long-term shares, receivables or term deposits" do
    shares = create_zakat_account(Investment.new, balance: 50_000, subtype: "brokerage")
    owed = create_zakat_account(OtherAsset.new, balance: 3000)
    create_zakat_account(Depository.new, balance: 9000, subtype: "cd")
    classify(shares, "long_term")
    classify(owed, "receivable")

    result = assessment

    assert_equal %i[exempt exempt exempt], result.lines.map(&:status)
    assert_equal %i[interest company_zakat], result.notices
  end

  test "counts only the uninvested cash of a long-term shares account (agreed point 24)" do
    shares = create_zakat_account(Investment.new, balance: 10_000, subtype: "brokerage")
    shares.balances.create!(date: Date.current, currency: "USD", balance: 10_000, start_cash_balance: 2_000, start_non_cash_balance: 8_000)
    classify(shares, "long_term")

    result = assessment
    line = result.lines.first

    assert_equal :zakatable, line.status
    assert_equal Money.new(2_000, "USD"), line.counted
    assert_equal [ :company_zakat ], result.notices
  end

  test "does not count retirement or life insurance before they are received" do
    create_zakat_account(Investment.new, balance: 50_000, subtype: "401k")
    create_zakat_account(Investment.new, balance: 20_000, subtype: "life_insurance")

    result = assessment

    assert_equal %i[exempt exempt], result.lines.map(&:status)
    assert_equal [ :life_insurance ], result.notices
  end

  test "counts worn jewelry only when the user chooses to" do
    jewelry = create_zakat_account(OtherAsset.new, balance: 4000)
    classify(jewelry, "jewelry_worn")

    assert_equal Money.new(0, "USD"), assessment.zakatable_total
    assert_equal Money.new(4000, "USD"), assessment(profile: Zakat::Profile.new(include_worn_jewelry: true)).zakatable_total
  end

  test "asks again about an account saved with a category that no longer exists" do
    account = create_zakat_account(OtherAsset.new, balance: 4000)
    classify(account, "receivable").update_column(:category, "doubtful_receivable")

    assert_equal [ :needs_info ], assessment.lines.map(&:status)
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
    def assessment(date: Date.current, profile: nil)
      Zakat::Assessment.new(user: @user, date: date, profile: profile)
    end

    def deducting_debts
      Zakat::Profile.new(deduct_debts: true)
    end

    def classify(account, category, **attributes)
      Zakat::Classification.create!(user: account.owner, account: account, category: category, **attributes)
    end
end
