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

  test "asks for the date and unfinished accounts before the details" do
    get zakat_path

    assert_select "#zakat-todo input[name='zakat_profile[last_paid_on]']"
    assert_select "#zakat-todo ##{ActionView::RecordIdentifier.dom_id(accounts(:property), :zakat)}"
    assert_select "input[name='zakat_profile[last_paid_on]']", count: 1
  end

  test "moves the date into the settings once it is entered" do
    @user.create_zakat_profile!(last_paid_on: 1.month.ago.to_date)

    get zakat_path

    assert_select "#zakat-todo input[name='zakat_profile[last_paid_on]']", count: 0
    assert_select "input[name='zakat_profile[last_paid_on]']", count: 1
  end

  test "lists unpaid earlier years with their total, in both languages" do
    @user.create_zakat_profile!(last_paid_on: Date.current - 354 * 4)

    get zakat_path

    assert_select "h2", "Unpaid years"
    assert_select "body", /With 3 earlier unpaid years/

    get zakat_path(locale: :ar)

    assert_response :success
    assert_select "h2", "السنوات التي لم تُزكَّ"
    assert_select ".translation_missing", count: 0
  end

  test "has no unpaid years section when only the latest year is due" do
    @user.create_zakat_profile!(last_paid_on: Date.current - 354)

    get zakat_path

    assert_select "h2", { text: "Unpaid years", count: 0 }
  end

  test "still renders when the metal price is unavailable" do
    Zakat::MetalPrice.stubs(:quote).returns(nil)

    get zakat_path

    assert_response :success
    assert_select "body", /metal price could not be fetched/
  end

  test "saves the nisab metal and the optional rules" do
    patch zakat_profile_path, params: { zakat_profile: {
      nisab_metal: "silver", deduct_debts: "1", include_worn_jewelry: "0"
    } }

    profile = @user.reload.zakat_profile
    assert_equal "silver", profile.nisab_metal
    assert profile.deduct_debts
    assert_not profile.include_worn_jewelry
  end

  test "rejects an unknown nisab metal" do
    patch zakat_profile_path, params: { zakat_profile: { nisab_metal: "copper" } }

    assert_redirected_to zakat_path
    assert flash[:alert].present?
    assert_nil @user.reload.zakat_profile
  end

  test "shows the page in Arabic, right to left, with every text translated" do
    get zakat_path(locale: :ar)

    assert_response :success
    assert_select "html[dir=rtl]"
    assert_select "h1", "الزكاة"
    assert_select ".translation_missing", count: 0
  end

  test "switches language and keeps the same address" do
    patch user_path(@user), params: { user: { locale: "ar", redirect_to: "zakat" } }

    assert_redirected_to zakat_path
    follow_redirect!
    assert_select "html[dir=rtl]"
    assert_equal "ar", @user.reload.locale
  end

  test "has an Arabic text for every English one" do
    keys = ->(locale) { flat_keys(YAML.load_file(Rails.root.join("config/locales/views/zakat/#{locale}.yml"))[locale]) }
    plural_forms = /\.(zero|two|few|many)\z/

    assert_equal keys.call("en"), keys.call("ar").grep_v(plural_forms)
  end

  test "saves the Zakat year" do
    patch zakat_profile_path, params: { zakat_profile: { last_paid_on: "2025-01-10" } }

    assert_redirected_to zakat_path
    assert_equal Date.new(2025, 1, 10), @user.reload.zakat_profile.last_paid_on
  end

  test "ignores a metal price typed by the user" do
    patch zakat_profile_path, params: { zakat_profile: { nisab_metal: "gold", manual_gold_price: "1" } }

    assert_nil @user.reload.zakat_profile.manual_gold_price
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

  private
    def flat_keys(hash, prefix = "")
      hash.flat_map { |key, value| value.is_a?(Hash) ? flat_keys(value, "#{prefix}#{key}.") : "#{prefix}#{key}" }.sort
    end
end
