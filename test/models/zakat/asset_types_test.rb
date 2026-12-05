require "test_helper"

# The Zakat type chosen on Sure's account forms: its default percentage from
# the approved rulings, the user's own percentage, and the user's share.
class Zakat::AssetTypesTest < ActiveSupport::TestCase
  include ZakatTestHelper

  setup do
    @user = users(:family_admin)
    @user.owned_accounts.update_all(status: "disabled")
  end

  test "every type belongs to an account type and a category that account allows" do
    Zakat::AssetType::ALL.each_value do |type|
      account = Account.new(accountable: type.accountable.constantize.new)
      assert_includes Zakat::Classification.allowed_categories_for(account), type.category, type.key
    end
  end

  test "retirement is not counted by default, as our scholar ruled" do
    retirement = create_zakat_account(Investment.new, balance: 40_000, subtype: "401k")
    track(retirement, asset_type: "retirement_pretax")

    assert_equal :exempt, line_for(retirement).status
  end

  test "a percentage set by the user counts that share" do
    retirement = create_zakat_account(Investment.new, balance: 40_000, subtype: "401k")
    track(retirement, asset_type: "retirement_pretax", zakatable_percentage: 25)

    line = line_for(retirement)
    assert_equal :zakatable, line.status
    assert_equal Money.new(10_000, "USD"), line.counted
  end

  test "an other asset counts in full by default, or the share the user sets" do
    item = create_zakat_account(OtherAsset.new, balance: 2_000)
    track(item, asset_type: "other")
    assert_equal Money.new(2_000, "USD"), line_for(item).counted

    track(item, asset_type: "other", zakatable_percentage: 40)
    assert_equal Money.new(800, "USD"), line_for(item).counted
  end

  test "crypto counts in full, held or traded" do
    coins = create_zakat_account(Crypto.new, balance: 3_000)
    track(coins, asset_type: "crypto_traded")

    assert_equal Money.new(3_000, "USD"), line_for(coins).counted
  end

  test "business inventory counts the user's share; equipment does not count" do
    stock = create_zakat_account(OtherAsset.new, balance: 10_000)
    tools = create_zakat_account(OtherAsset.new, balance: 8_000)
    track(stock, asset_type: "business_inventory", ownership_percentage: 33)
    track(tools, asset_type: "business_equipment")

    assert_equal Money.new(3_300, "USD"), line_for(stock).counted
    assert_equal :exempt, line_for(tools).status
  end

  test "money owed to the user is not counted unless they set a percentage" do
    loan = create_zakat_account(OtherAsset.new, balance: 5_000)
    track(loan, asset_type: "money_owed")
    assert_equal :exempt, line_for(loan).status

    track(loan, asset_type: "money_owed", zakatable_percentage: 100)
    assert_equal Money.new(5_000, "USD"), line_for(loan).counted
  end

  test "long-term shares keep their rule: only uninvested cash counts" do
    shares = create_zakat_account(Investment.new, balance: 10_000, subtype: "brokerage")
    shares.balances.create!(date: Date.current, currency: "USD", balance: 10_000, start_cash_balance: 2_000, start_non_cash_balance: 8_000)
    track(shares, asset_type: "long_term_shares")

    assert_equal Money.new(2_000, "USD"), line_for(shares).counted
  end

  test "picks a type from what Sure already knows about the account" do
    assert_equal "retirement_after_tax", Zakat::AssetType.default_key_for(Account.new(accountable: Investment.new(subtype: "roth_ira")))
    assert_equal "rental_property", Zakat::AssetType.default_key_for(Account.new(accountable: Property.new(subtype: "investment_property")))
    assert_equal "crypto_held", Zakat::AssetType.default_key_for(Account.new(accountable: Crypto.new))
  end

  test "rejects a type made for another kind of account" do
    coins = create_zakat_account(Crypto.new, balance: 100)

    assert_not Zakat::AssetDetails.new(user: @user, account: coins).save(params(asset_type: "primary_residence"))
  end

  private
    def params(**attributes)
      ActionController::Parameters.new(attributes.merge(track: "1").transform_values(&:to_s)).permit!
    end

    def track(account, **attributes)
      assert Zakat::AssetDetails.new(user: @user, account: account).save(params(**attributes))
    end

    def line_for(account)
      Zakat::Assessment.new(user: @user, profile: Zakat::Profile.new).lines.find { |line| line.account == account }
    end
end
