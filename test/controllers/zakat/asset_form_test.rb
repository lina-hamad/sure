require "test_helper"

# The Zakat section inside Sure's own "other asset" form.
class Zakat::AssetFormTest < ActionDispatch::IntegrationTest
  setup do
    sign_in @user = users(:family_admin)
    ensure_tailwind_build
    Zakat::MetalPrice.stubs(:quote).returns(nil)
  end

  test "asks to set up Zakat first, while the asset form works as before" do
    get new_other_asset_path

    assert_response :success
    assert_select "#zakat-asset-fields", text: /Set up Zakat first/
    assert_select "#zakat-asset-fields a[href=?]", zakat_setup_path
    assert_select "input[name='zakat[track]']", count: 0
  end

  test "shows the Zakat section with the weighing guide once Zakat is set up" do
    @user.create_zakat_profile!(setup_completed_at: Time.current)

    get new_other_asset_path

    assert_select "input[type=checkbox][name='zakat[track]']"
    assert_select "select[name='zakat[metal_type]'] option[value=gold_21]"
    assert_select "dialog[data-zakat-guide-target=dialog] section", 5
    assert_select ".translation_missing", count: 0
  end

  test "creates the asset in Sure and saves its Zakat details with it" do
    @user.create_zakat_profile!(setup_completed_at: Time.current)

    assert_difference -> { Account.count } => 1, -> { Zakat::Classification.count } => 1 do
      post other_assets_path, params: {
        account: { name: "Wedding ring", balance: 1_000, currency: "USD", accountable_type: "OtherAsset", opening_balance_date: "2026-01-01" },
        zakat: { track: "1", metal_type: "gold_21", weight_grams: "8.5", personal_jewelry: "1", include_in_zakat: "1", already_paid: "0", zakatable_percentage: "100" }
      }
    end

    classification = Zakat::Classification.last
    assert_equal [ "Wedding ring", "gold_21", BigDecimal("8.5"), "jewelry_worn" ],
                 [ classification.account.name, classification.metal_type, classification.weight_grams, classification.category ]
  end

  test "the crypto, investment and property forms carry the same Zakat section" do
    @user.create_zakat_profile!(setup_completed_at: Time.current)

    { new_crypto_path => "crypto_held", new_investment_path => "long_term_shares" }.each do |path, default_type|
      get path
      assert_select "select[name='zakat[asset_type]'] option[selected][value=#{default_type}]"
    end

    get edit_property_path(accounts(:property))
    assert_select "#zakat-asset-fields"
  end

  test "the property form asks for facts, with no toggle or percentage" do
    @user.create_zakat_profile!(setup_completed_at: Time.current)

    get edit_property_path(accounts(:property))

    assert_select "#zakat-asset-fields section h3", 4
    assert_select "input[type=radio][name='zakat[original_purpose]']", Zakat::PropertyClassifier::PURPOSES.size
    assert_select "select[name='zakat[current_use]'] option[value=held_for_sale]"
    assert_select "input[name='zakat[zakatable_percentage]']", count: 0
    assert_select "input[name='zakat[include_in_zakat]']", count: 0
    assert_select ".translation_missing", count: 0
  end

  test "editing a property saves its facts and shows the decision" do
    @user.create_zakat_profile!(setup_completed_at: Time.current)
    property = accounts(:property)

    patch property_path(property), params: {
      account: { name: property.name },
      zakat: { track: "1", asset_type: "vacant_land", ownership_percentage: "50", acquisition_method: "purchased", acquired_on: "2024-02-01",
               original_purpose: "trade_resale", current_use: "vacant", purpose_changed: "0" }
    }

    classification = Zakat::Classification.find_by!(user: @user, account: property)
    assert_equal [ :trade_asset, "trade_goods" ], [ classification.property_result.status, classification.category ]
    assert_select "#zakat-property-result", text: /Trade asset/ if response.successful?
  end

  test "creates a crypto account in Sure and saves its Zakat type with it" do
    @user.create_zakat_profile!(setup_completed_at: Time.current)

    post cryptos_path, params: {
      account: { name: "Exchange BTC", balance: 2_000, currency: "USD", accountable_type: "Crypto", opening_balance_date: "2026-01-01" },
      zakat: { track: "1", asset_type: "crypto_traded", zakatable_percentage: "100", include_in_zakat: "1", already_paid: "0" }
    }

    classification = Zakat::Classification.find_by!(user: @user, account: Account.find_by!(name: "Exchange BTC"))
    assert_equal [ "crypto_traded", "crypto" ], [ classification.asset_type, classification.category ]
  end

  test "saves nothing for Zakat before the setup, even if the fields are sent" do
    assert_difference -> { Account.count } => 1, -> { Zakat::Classification.count } => 0 do
      post other_assets_path, params: {
        account: { name: "Gold bar", balance: 5_000, currency: "USD", accountable_type: "OtherAsset", opening_balance_date: "2026-01-01" },
        zakat: { track: "1", metal_type: "gold_24", weight_grams: "50" }
      }
    end
  end
end
