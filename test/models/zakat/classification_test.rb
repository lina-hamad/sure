require "test_helper"

class Zakat::ClassificationTest < ActiveSupport::TestCase
  include ZakatTestHelper

  setup do
    @user = users(:empty)
  end

  test "rejects a category that does not fit the account type" do
    account = create_zakat_account(Depository.new, balance: 100)
    classification = Zakat::Classification.new(user: @user, account: account, category: "rental")

    assert_not classification.valid?
    assert classification.errors.of_kind?(:category, :inclusion)
  end

  test "settles investment subtypes whose name is enough" do
    expected = { "gold_etf" => "gold_silver", "roth_ira" => "retirement", "fd" => "time_deposit",
                 "corporate_bond" => "bond", "sgb" => "not_supported", "brokerage" => nil }

    expected.each do |subtype, category|
      account = create_zakat_account(Investment.new, balance: 100, subtype: subtype)

      assert_equal [ category ], [ Zakat::Classification.default_category_for(account) ], subtype
    end
  end

  test "knows every category it offers" do
    known = Zakat::Classification::ZAKATABLE + Zakat::Classification::EXEMPT +
      Zakat::Classification::DEBTS + %w[jewelry_worn not_supported]

    assert_empty Zakat::Classification::ALLOWED.values.flatten.uniq - known
  end

  test "rejects an account the user does not own" do
    account = create_zakat_account(Depository.new, balance: 100)
    classification = Zakat::Classification.new(user: users(:family_admin), account: account, category: "cash")

    assert_not classification.valid?
    assert classification.errors.of_kind?(:account, :invalid)
  end
end
