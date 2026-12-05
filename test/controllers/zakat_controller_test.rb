require "test_helper"

class ZakatControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:family_admin)
    sign_in @user
  end

  test "asks for metal prices before working out the nisab" do
    get zakat_path

    assert_response :success
    assert_select "#zakat-result", text: /gold and silver prices/
    assert_select "#zakat-result a[href=?]", edit_zakat_profile_path
    assert_select "#zakat-steps", count: 0
  end

  test "shows the answer first and keeps the details in closed panels" do
    @user.create_zakat_profile!(gold_price_per_gram: 100, silver_price_per_gram: 1)

    get zakat_path

    assert_response :success
    assert_select "#zakat-due"
    assert_select "details#zakat-steps:not([open]) li", 6
    assert_select "details#zakat-accounts:not([open]) li", text: /#{accounts(:depository).name}/
    assert_select "details#zakat-monthly:not([open]) turbo-frame#zakat-monthly-table[loading=lazy]"
    assert_select ".translation_missing", 0
  end

  test "loads the month-by-month table on its own" do
    @user.create_zakat_profile!(gold_price_per_gram: 100, silver_price_per_gram: 1)

    get monthly_zakat_path

    assert_response :success
    assert_select "turbo-frame#zakat-monthly-table tbody tr", 12
  end

  test "opens the settings in a dialog" do
    get edit_zakat_profile_path

    assert_response :success
    assert_select "dialog form#zakat-settings"
  end

  test "renders in Arabic" do
    @user.create_zakat_profile!(gold_price_per_gram: 100, silver_price_per_gram: 1)

    get zakat_path(locale: "ar")

    assert_select "html[dir=rtl]"
    assert_select "h1", text: "الزكاة"
    assert_select ".translation_missing", 0
  end

  test "saves the user's own settings" do
    patch zakat_profile_path, params: { zakat_profile: { nisab_basis: "silver", debt_deduction: "full", gold_price_per_gram: 120, silver_price_per_gram: 1.5 } }

    assert_redirected_to zakat_path
    profile = @user.reload.zakat_profile
    assert_equal "silver", profile.nisab_basis
    assert profile.deduct_debts?
    assert_nil users(:family_member).zakat_profile
  end

  test "rejects a zakat date in the future" do
    patch zakat_profile_path, params: { zakat_profile: { zakat_date: Date.current + 1 } }

    assert_redirected_to zakat_path
    assert_nil @user.reload.zakat_profile
  end

  test "saves zakat answers for an account the user can edit" do
    account = accounts(:investment)

    patch zakat_account_path(account), params: { zakat_account_setting: { category: "trade", company_pays_zakat: "no", zakatable_percent: 30 } }

    assert_redirected_to zakat_path
    setting = account.reload.zakat_account_setting
    assert_equal "trade", setting.category
    assert_equal 30, setting.zakatable_percent
  end

  test "a member cannot change zakat answers for an account shared read only" do
    sign_in users(:family_member)

    patch zakat_account_path(accounts(:credit_card)), params: { zakat_account_setting: { category: "cash" } }
    assert_response :not_found

    get edit_zakat_account_path(accounts(:depository))
    assert_response :success
  end
end
