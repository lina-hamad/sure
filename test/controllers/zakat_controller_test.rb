require "test_helper"

class ZakatControllerTest < ActionDispatch::IntegrationTest
  include ZakatTestHelper

  setup do
    sign_in @user = users(:family_admin)
    ensure_tailwind_build
    Zakat::MetalPrice.stubs(:quote).returns(Zakat::MetalPrice::Quote.new(metal: "gold", per_gram: Money.new(100, "USD"), date: Date.current, source: :market))
  end

  test "shows the calculation and each owned account" do
    get zakat_path

    assert_response :success
    assert_select "h1", "Zakat"
    assert_select "##{ActionView::RecordIdentifier.dom_id(accounts(:depository), :zakat)}"
  end

  test "still renders when the metal price is unavailable" do
    Zakat::MetalPrice.stubs(:quote).returns(nil)

    get zakat_path

    assert_response :success
    assert_select "body", /metal price could not be fetched/
  end

  test "saves the nisab metal and the optional rules" do
    patch zakat_profile_path, params: { zakat_profile: {
      nisab_metal: "silver", manual_silver_price: "1.2", deduct_debts: "1", include_worn_jewelry: "0"
    } }

    profile = @user.reload.zakat_profile
    assert_equal "silver", profile.nisab_metal
    assert_equal "USD", profile.manual_silver_price_currency
    assert profile.deduct_debts
    assert_not profile.include_worn_jewelry
  end

  test "rejects an unknown nisab metal" do
    patch zakat_profile_path, params: { zakat_profile: { nisab_metal: "copper" } }

    assert_redirected_to zakat_path
    assert flash[:alert].present?
    assert_nil @user.reload.zakat_profile
  end

  test "saves the Zakat year" do
    patch zakat_profile_path, params: { zakat_profile: { last_paid_on: "2025-01-10", manual_gold_price: "110" } }

    assert_redirected_to zakat_path
    profile = @user.reload.zakat_profile
    assert_equal Date.new(2025, 1, 10), profile.last_paid_on
    assert_equal "USD", profile.manual_gold_price_currency
  end

  test "saves and clears how an account counts" do
    account = accounts(:property)

    patch zakat_account_classification_path(account), params: { zakat_classification: { category: "trade_goods" } }

    assert_equal "trade_goods", Zakat::Classification.find_by!(user: @user, account: account).category

    patch zakat_account_classification_path(account), params: { zakat_classification: { category: "" } }

    assert_not Zakat::Classification.exists?(user: @user, account: account)
  end

  test "does not let a user classify an account they do not own" do
    sign_in users(:family_member)

    assert_no_difference "Zakat::Classification.count" do
      patch zakat_account_classification_path(accounts(:depository)), params: { zakat_classification: { category: "not_supported" } }
    end

    assert_response :not_found
  end
end
