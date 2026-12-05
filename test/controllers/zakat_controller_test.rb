require "test_helper"

class ZakatControllerTest < ActionDispatch::IntegrationTest
  include ZakatTestHelper

  setup do
    sign_in @user = users(:family_admin)
    # The Zakat pages ask for the first-time setup until it is done.
    @user.create_zakat_profile!(setup_completed_at: Time.current)
    ensure_tailwind_build
    Zakat::MetalPrice.stubs(:quote).returns(Zakat::MetalPrice::Quote.new(metal: "gold", per_gram: Money.new(100, "USD"), date: Date.current, source: :market))
  end

  test "shows the calculation and each owned account" do
    get zakat_path

    assert_response :success
    assert_select "h1", "Zakat"
    assert_select "##{ActionView::RecordIdentifier.dom_id(accounts(:depository), :zakat)}"
  end

  test "ends with the booklet, open on its first page" do
    get zakat_path

    assert_select "[data-controller=zakat-booklet] [data-zakat-booklet-target=page]", count: 7
    assert_select "[data-zakat-booklet-target=page]:not(.hidden)", count: 1
  end

  test "loads the hawl line on its own, after the headline figure" do
    get zakat_path
    assert_select "turbo-frame#zakat_timeline[loading=lazy][src=?]", zakat_timeline_path

    get zakat_timeline_path
    assert_response :success
    assert_select "turbo-frame#zakat_timeline [data-controller=multi-series-chart][role=img]"
  end

  test "shows the hawl line in Arabic with every text translated" do
    get zakat_timeline_path(locale: :ar)

    assert_response :success
    assert_select ".translation_missing", count: 0
    assert_select "turbo-frame#zakat_timeline", text: /النصاب/
  end

  test "asks for the date and unfinished accounts before the details" do
    get zakat_path

    assert_select "#zakat-todo input[name='zakat_profile[last_paid_on]']"
    assert_select "#zakat-todo ##{ActionView::RecordIdentifier.dom_id(accounts(:property), :zakat)}"
    assert_select "input[name='zakat_profile[last_paid_on]']", count: 1
  end

  test "moves the date into the settings once it is entered" do
    @user.zakat_profile.update!(last_paid_on: 1.month.ago.to_date)

    get zakat_path

    assert_select "#zakat-todo input[name='zakat_profile[last_paid_on]']", count: 0
    assert_select "input[name='zakat_profile[last_paid_on]']", count: 1
  end

  test "lists unpaid earlier years with their total, in both languages" do
    @user.zakat_profile.update!(last_paid_on: Date.current - 354 * 4)

    get zakat_path

    assert_select "h2", "Unpaid years"
    assert_select "body", /With 3 earlier unpaid years/

    get zakat_path(locale: :ar)

    assert_response :success
    assert_select "h2", "السنوات التي لم تُزكَّ"
    assert_select ".translation_missing", count: 0
  end

  test "has no unpaid years section when only the latest year is due" do
    @user.zakat_profile.update!(last_paid_on: Date.current - 354)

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
    assert_equal "gold", @user.reload.zakat_profile.nisab_metal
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
    # Arabic is offered only through the address now, so the saved choice
    # does not switch the page.
    assert_select "html[dir=ltr]"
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

  test "takes no amount per debt, as debts are deducted in full or not at all" do
    loan = accounts(:loan)

    patch zakat_account_classification_path(loan), params: { zakat_classification: { category: "debt_due", due_amount: "5" } }

    assert_nil Zakat::Classification.find_by(user: @user, account: loan)&.due_amount
  end

  test "does not let a user classify an account they do not own" do
    sign_in users(:family_member)

    assert_no_difference "Zakat::Classification.count" do
      patch zakat_account_classification_path(accounts(:depository)), params: { zakat_classification: { category: "not_supported" } }
    end

    assert_response :not_found
  end

  test "the Calculate button disables itself while it runs" do
    get zakat_path

    assert_select "form[action=?][method=post] button#zakat-calculate[data-turbo-submits-with]", zakat_calculate_path
  end

  test "pressing Calculate many times refreshes the price once and saves nothing" do
    Rails.stubs(:cache).returns(ActiveSupport::Cache::MemoryStore.new)
    Zakat::MetalPrice.expects(:refresh).once

    assert_no_difference -> { Zakat::Classification.count + Zakat::Profile.count } do
      5.times do
        post zakat_calculate_path
        assert_redirected_to zakat_path
      end
    end
    assert_equal I18n.t("zakat.calculate.done"), flash[:notice]
  end

  test "Calculate refreshes the price again after the cooldown" do
    Rails.stubs(:cache).returns(ActiveSupport::Cache::MemoryStore.new)
    Zakat::MetalPrice.expects(:refresh).twice

    post zakat_calculate_path
    travel ZakatController::CALCULATE_COOLDOWN + 1.second do
      post zakat_calculate_path
    end
  end

  test "Calculate stops after too many presses in a minute" do
    # The test cache keeps nothing, so report an 11th press in this minute.
    ZakatController.cache_store.stubs(:increment).returns(11)
    Zakat::MetalPrice.expects(:refresh).never

    post zakat_calculate_path

    assert_redirected_to zakat_path
    assert_equal I18n.t("zakat.calculate.too_many"), flash[:alert]
  end

  private
    def flat_keys(hash, prefix = "")
      hash.flat_map { |key, value| value.is_a?(Hash) ? flat_keys(value, "#{prefix}#{key}.") : "#{prefix}#{key}" }.sort
    end
end
