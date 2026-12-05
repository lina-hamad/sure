require "test_helper"

class Zakat::SetupsControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in @user = users(:family_admin)
    ensure_tailwind_build
    Zakat::MetalPrice.stubs(:quote).returns(nil)
  end

  test "sends a first-time user from every Zakat page to the setup" do
    [ zakat_path, zakat_assets_path, zakat_timeline_path ].each do |path|
      get path
      assert_redirected_to zakat_setup_path
    end
  end

  test "welcomes the user by name" do
    get zakat_setup_path

    assert_response :success
    assert_select "h1", /#{@user.first_name}/
    assert_select "a[href=?]", zakat_setup_path(step: "fiqh")
  end

  test "shows every school but lets only the Shafi'i one be chosen" do
    get zakat_setup_path(step: "fiqh")

    assert_response :success
    assert_select "input[type=radio][name='zakat_profile[madhab]']", 4
    assert_select "input[type=radio][name='zakat_profile[madhab]'][value=shafii]:not([disabled])"
    %w[hanafi maliki hanbali].each do |madhab|
      assert_select "input[type=radio][name='zakat_profile[madhab]'][value=#{madhab}][disabled]"
    end
    assert_select ".translation_missing", count: 0
  end

  test "saves the choices, finishes the setup and opens My Assets" do
    patch zakat_setup_path, params: { zakat_profile: {
      madhab: "shafii", nisab_metal: "silver", calendar: "gregorian", nisab_reached_on: "2026-01-10",
      deduct_debts: "1", include_worn_jewelry: "0"
    } }

    assert_redirected_to zakat_assets_path
    profile = @user.reload.zakat_profile
    assert profile.set_up?
    assert_equal [ "shafii", "silver", "gregorian", Date.new(2026, 1, 10), true ],
                 [ profile.madhab, profile.nisab_metal, profile.calendar, profile.nisab_reached_on, profile.deduct_debts ]

    get zakat_path
    assert_response :success
  end

  test "refuses a school that is not available yet" do
    patch zakat_setup_path, params: { zakat_profile: { madhab: "hanafi", nisab_metal: "gold", calendar: "hijri" } }

    assert_response :unprocessable_entity
    assert_not @user.reload.zakat_profile&.set_up?
  end

  test "ignores a metal price sent with the setup" do
    patch zakat_setup_path, params: { zakat_profile: { madhab: "shafii", nisab_metal: "gold", calendar: "hijri", manual_gold_price: "1" } }

    assert_nil @user.reload.zakat_profile.manual_gold_price
  end
end
