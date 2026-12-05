require "test_helper"

class Zakat::AssetsControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in @user = users(:family_admin)
    ensure_tailwind_build
    @user.create_zakat_profile!(setup_completed_at: Time.current)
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
end
