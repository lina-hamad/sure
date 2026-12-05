require "test_helper"

class Zakat::AssetsControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in @user = users(:family_admin)
    ensure_tailwind_build
    @user.create_zakat_profile!(setup_completed_at: Time.current)
  end

  test "the Zakat item in the navigation opens My Assets" do
    get root_path

    assert_select "a[href=?]", zakat_assets_path, minimum: 1
  end

  test "shows the totals, the Cash & Savings section and the debts tab" do
    get zakat_assets_path

    assert_response :success
    assert_select "#zakat-total-assets"
    assert_select "#zakat-total-liabilities"
    assert_select "#zakat-cash-savings [data-zakat-search-target=row]", text: /#{accounts(:depository).name}/
    assert_select "[role=tab]", text: /\AAssets \(\d+\)\z/
    assert_select "[role=tab]", text: /\ADebts \(\d+\)\z/
    assert_select ".translation_missing", count: 0
  end

  test "lists only the accounts the user owns" do
    sign_in users(:family_member)
    users(:family_member).create_zakat_profile!(setup_completed_at: Time.current)

    get zakat_assets_path

    assert_response :success
    assert_select "[data-zakat-search-target=row]", text: /#{accounts(:depository).name}/, count: 0
  end

  test "the Add Asset dialog has the category, value, date, name and default settings" do
    Zakat::MetalPrice.stubs(:quote).returns(nil)
    get zakat_assets_path
    assert_select "a[href=?]", zakat_new_asset_path

    get zakat_new_asset_path

    assert_response :success
    assert_select "#zakat-quick-asset" do
      assert_select "select[name='zakat[asset_type]'] option[selected][value=other]"
      assert_select "select[name='zakat[asset_type]'] option[value=primary_residence]", count: 0
      assert_select "input[name='account[balance]'][required]"
      assert_select "input[type=date][name='account[opening_balance_date]']"
      assert_select "input[name='account[name]']:not([required])"
      assert_select "button[name=next][value=close]"
      assert_select "button[name=next][value=another]"
    end
    assert_select ".translation_missing", count: 0
  end

  test "Save & close creates a Sure account with its Zakat details, owned by the user" do
    assert_difference -> { Account.count } => 1, -> { Zakat::Classification.count } => 1 do
      post zakat_assets_path, params: { next: "close", account: { balance: "1500", opening_balance_date: "2025-06-01", name: "" },
                                        zakat: { asset_type: "other", zakatable_percentage: "100", include_in_zakat: "1", already_paid: "0" } }
    end
    assert_redirected_to zakat_assets_path

    account = Account.order(:created_at).last
    assert_equal [ "Other", "OtherAsset", 1500, @user ], [ account.name, account.accountable_type, account.balance.to_i, account.owner ]
    assert_equal Date.new(2025, 6, 1), account.entries.order(:date).first.date
    assert_equal "other", Zakat::Classification.find_by!(user: @user, account: account).asset_type
  end

  test "Save & add another opens the dialog again" do
    post zakat_assets_path, params: { next: "another", account: { balance: "200", name: "Coins" }, zakat: { asset_type: "crypto_held" } }

    assert_redirected_to zakat_new_asset_path
    assert_equal "Crypto", Account.find_by!(name: "Coins").accountable_type
  end

  test "every category can be added" do
    Zakat::AssetsController.quick_types.each do |type|
      post zakat_assets_path, params: { account: { balance: "100", name: "Quick #{type.key}" }, zakat: { asset_type: type.key, metal_type: ("gold_21" if type.metal), weight_grams: ("5" if type.metal) } }
      assert_redirected_to zakat_assets_path, type.key
      assert_equal type.accountable, Account.find_by!(name: "Quick #{type.key}").accountable_type
    end
  end

  test "rejects property, unknown types and negative values, and saves nothing" do
    assert_no_difference -> { Account.count } do
      post zakat_assets_path, params: { account: { balance: "100" }, zakat: { asset_type: "primary_residence" } }
      assert_response :unprocessable_entity
      post zakat_assets_path, params: { account: { balance: "100" }, zakat: { asset_type: "made_up" } }
      assert_response :unprocessable_entity
      post zakat_assets_path, params: { account: { balance: "-5" }, zakat: { asset_type: "other" } }
      assert_response :unprocessable_entity
    end
  end

  test "a future acquired date is treated as today" do
    post zakat_assets_path, params: { account: { balance: "100", name: "Later", opening_balance_date: (Date.current + 30).to_s }, zakat: { asset_type: "other" } }

    assert Account.find_by!(name: "Later").entries.minimum(:date) <= Date.current
  end

  test "needs Zakat to be set up first" do
    @user.zakat_profile.update!(setup_completed_at: nil)

    assert_no_difference -> { Account.count } do
      post zakat_assets_path, params: { account: { balance: "100" }, zakat: { asset_type: "other" } }
    end
    assert_redirected_to zakat_setup_path
  end
end
