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

  test "requires the zakatable share for long-term shares" do
    account = create_zakat_account(Investment.new, balance: 100)
    classification = Zakat::Classification.new(user: @user, account: account, category: "long_term")

    assert_not classification.valid?
    assert classification.errors.of_kind?(:zakatable_percentage, :blank)
  end

  test "rejects an account the user does not own" do
    account = create_zakat_account(Depository.new, balance: 100)
    classification = Zakat::Classification.new(user: users(:family_admin), account: account, category: "cash")

    assert_not classification.valid?
    assert classification.errors.of_kind?(:account, :invalid)
  end
end
