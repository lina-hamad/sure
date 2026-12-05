require "test_helper"

# The property spec, case by case (Shafi'i): the user gives facts, the
# classifier decides, and unresolved cases never get a ruling.
class Zakat::PropertyClassifierTest < ActiveSupport::TestCase
  include ZakatTestHelper

  BOUGHT = { acquisition_method: "purchased", acquired_on: Date.new(2023, 3, 1) }.freeze

  test "case 1: a home the user lives in is not zakatable" do
    assert_decision :non_zakatable, :residence, asset_type: "primary_residence", original_purpose: "personal_use", current_use: "personal_use", **BOUGHT
  end

  test "case 2: a second home kept for personal use is not zakatable" do
    assert_decision :non_zakatable, :residence, asset_type: "second_home", original_purpose: "personal_use", current_use: "personal_use", **BOUGHT
  end

  test "case 3: a rented property is not zakatable and its rent is tracked as cash" do
    result = decide(asset_type: "rental_property", original_purpose: "rental", current_use: "rented_out", **BOUGHT)

    assert_equal [ :non_zakatable_property, :rental ], [ result.status, result.case_key ]
    assert result.rent_as_cash?
    assert_not result.value_included?
  end

  test "case 4: a rental between tenants stays not zakatable" do
    assert_decision :non_zakatable_property, :rental_vacant, asset_type: "rental_property", original_purpose: "rental", current_use: "vacant", **BOUGHT
  end

  test "case 5: rented land is not zakatable and its rent is cash" do
    assert decide(asset_type: "vacant_land", original_purpose: "rental", current_use: "rented_out", **BOUGHT).rent_as_cash?
    assert_decision :non_zakatable_property, :rental_land, asset_type: "vacant_land", original_purpose: "rental", current_use: "rented_out", **BOUGHT
  end

  test "case 6: land kept for personal use is not zakatable" do
    assert_decision :non_zakatable, :land_for_personal_use, asset_type: "vacant_land", original_purpose: "personal_use", current_use: "vacant", **BOUGHT
  end

  test "case 7: premises a business uses are not zakatable" do
    assert_decision :non_zakatable_property, :business_premises, asset_type: "commercial_property", original_purpose: "business_use", current_use: "business_use", **BOUGHT
  end

  test "case 8: bought to resell and offered for sale is a trade asset" do
    result = decide(asset_type: "other_property", original_purpose: "trade_resale", current_use: "held_for_sale", **BOUGHT)

    assert_equal [ :trade_asset, :trade ], [ result.status, result.case_key ]
    assert result.value_included?
  end

  test "case 9: land bought to resell, still vacant, is a trade asset" do
    assert_decision :trade_asset, :trade, asset_type: "vacant_land", original_purpose: "trade_resale", current_use: "vacant", **BOUGHT
  end

  test "case 10: bought to develop and sell is a trade asset" do
    assert_decision :trade_asset, :development, asset_type: "development_flip", original_purpose: "trade_resale", current_use: "under_development", **BOUGHT
  end

  test "case 11: inherited with the intention to sell is not a trade asset" do
    assert_decision :non_trade_property, :not_acquired_by_purchase, asset_type: "other_property", acquisition_method: "inherited",
                    original_purpose: "trade_resale", current_use: "held_for_sale"
  end

  test "case 12: an inherited or gifted home offered for sale is not a trade asset" do
    %w[inherited gifted].each do |method|
      assert_decision :non_trade_property, :inherited_or_gifted_for_sale, asset_type: "primary_residence", acquisition_method: method,
                      original_purpose: "personal_use", current_use: "held_for_sale"
    end
  end

  test "case 13: a home bought to live in and later offered for sale needs a scholar" do
    assert_decision :requires_fiqh_review, :later_offered_for_sale, asset_type: "primary_residence", original_purpose: "personal_use",
                    current_use: "held_for_sale", **BOUGHT
  end

  test "case 14: a change of intention needs a scholar, and keeps the original purpose" do
    facts = build(asset_type: "rental_property", original_purpose: "rental", current_use: "held_for_sale", purpose_changed: true,
                  previous_purpose: "rental", new_purpose: "trade_resale", purpose_changed_on: Date.new(2026, 1, 10), **BOUGHT)

    result = Zakat::PropertyClassifier.new(facts).call
    assert_equal [ :requires_fiqh_review, :intention_changed ], [ result.status, result.case_key ]
    assert_equal "rental", facts.original_purpose
    assert result.unresolved?
  end

  test "mixed use needs a scholar, whether flagged or chosen as the use" do
    assert_decision :requires_fiqh_review, :mixed_use, asset_type: "primary_residence", original_purpose: "personal_use", current_use: "personal_use",
                    mixed_use: true, **BOUGHT
    assert_decision :requires_fiqh_review, :mixed_use, asset_type: "primary_residence", original_purpose: "personal_use", current_use: "mixed_use", **BOUGHT
  end

  test "bought to resell but lived in, with no change reported, is a conflict for a scholar" do
    assert_decision :requires_fiqh_review, :conflict, asset_type: "other_property", original_purpose: "trade_resale", current_use: "personal_use", **BOUGHT
  end

  test "missing facts are named and give no ruling" do
    result = decide(asset_type: "primary_residence", acquisition_method: "purchased", original_purpose: "not_sure")

    assert_equal :requires_information, result.status
    assert_equal %i[original_purpose current_use acquired_on], result.missing
    assert result.unresolved?
    assert_not result.value_included?
  end

  test "a reported change needs its previous purpose, new purpose and date" do
    result = decide(asset_type: "rental_property", original_purpose: "rental", current_use: "rented_out", purpose_changed: true, **BOUGHT)

    assert_equal %i[previous_purpose new_purpose purpose_changed_on], result.missing
  end

  test "every reason and status has its text" do
    keys = %i[missing residence personal_use land_for_personal_use rental rental_vacant rental_land business_premises trade development
              not_acquired_by_purchase inherited_or_gifted_for_sale later_offered_for_sale intention_changed mixed_use conflict]
    keys.each { |key| assert I18n.exists?("zakat_property.reasons.#{key}", :en), key }
    Zakat::PropertyClassifier::STATUSES.each { |status| assert I18n.exists?("zakat_property.statuses.#{status}", :en), status }
  end

  class AssessmentTest < ActiveSupport::TestCase
    include ZakatTestHelper

    setup do
      @user = users(:family_admin)
      @user.owned_accounts.update_all(status: "disabled")
    end

    test "a trade asset counts the user's share of its market value" do
      land = create_zakat_account(Property.new, balance: 200_000)
      save(land, asset_type: "vacant_land", ownership_percentage: 50, original_purpose: "trade_resale", current_use: "vacant", **BOUGHT)

      line = line_for(land)
      assert_equal :zakatable, line.status
      assert_equal Money.new(100_000, "USD"), line.counted
    end

    test "a home and a rented flat are not counted, and the rent is not added" do
      home = create_zakat_account(Property.new, balance: 300_000)
      flat = create_zakat_account(Property.new, balance: 150_000)
      save(home, asset_type: "primary_residence", original_purpose: "personal_use", current_use: "personal_use", **BOUGHT)
      save(flat, asset_type: "rental_property", original_purpose: "rental", current_use: "rented_out", monthly_rental_income: 900, **BOUGHT)

      assert_equal %i[exempt exempt], [ line_for(home).status, line_for(flat).status ]
      assert_equal [ Money.new(0, "USD") ] * 2, [ line_for(home).counted, line_for(flat).counted ]
    end

    test "unresolved cases are pending and count nothing" do
      home = create_zakat_account(Property.new, balance: 300_000)
      save(home, asset_type: "primary_residence", original_purpose: "personal_use", current_use: "held_for_sale", **BOUGHT)

      line = line_for(home)
      assert_equal :fiqh_review, line.status
      assert_equal Money.new(0, "USD"), line.counted
      assert_includes assessment.pending_lines.map(&:account), home
    end

    test "no manual toggle or percentage decides a property" do
      home = create_zakat_account(Property.new, balance: 300_000)
      save(home, asset_type: "primary_residence", original_purpose: "trade_resale", current_use: "held_for_sale",
                 zakatable_percentage: 0, include_in_zakat: false, already_paid: true, **BOUGHT)

      classification = Zakat::Classification.find_by(user: @user, account: home)
      assert_nil classification.zakatable_percentage
      assert classification.include_in_zakat
      assert_not classification.already_paid
      assert_equal :zakatable, line_for(home).status
    end

    test "facts that do not apply are cleared" do
      home = create_zakat_account(Property.new, balance: 300_000)
      save(home, asset_type: "primary_residence", acquisition_method: "inherited", purchase_price: 90_000, original_purpose: "personal_use",
                 current_use: "personal_use", monthly_rental_income: 500, purpose_changed: false, new_purpose: "rental")

      classification = Zakat::Classification.find_by(user: @user, account: home)
      assert_nil classification.purchase_price
      assert_nil classification.monthly_rental_income
      assert_nil classification.new_purpose
    end

    test "a property line gives the classifier's reason" do
      flat = create_zakat_account(Property.new, balance: 150_000)
      save(flat, asset_type: "rental_property", original_purpose: "rental", current_use: "rented_out", **BOUGHT)

      helper = ActionView::Base.empty.extend(ZakatHelper)
      assert_equal I18n.t("zakat_property.reasons.rental"), helper.zakat_line_reason(line_for(flat))
    end

    private
      def save(account, **attributes)
        params = ActionController::Parameters.new(attributes.merge(track: "1").transform_values(&:to_s)).permit!
        assert Zakat::AssetDetails.new(user: @user, account: account).save(params)
      end

      def assessment = Zakat::Assessment.new(user: @user, profile: Zakat::Profile.new)
      def line_for(account) = assessment.lines.find { |line| line.account == account }
  end

  private
    def build(**attributes)
      Zakat::Classification.new(attributes)
    end

    def decide(**attributes)
      Zakat::PropertyClassifier.new(build(**attributes)).call
    end

    def assert_decision(status, case_key, **attributes)
      result = decide(**attributes)
      assert_equal [ status, case_key ], [ result.status, result.case_key ], attributes.inspect
    end
end
