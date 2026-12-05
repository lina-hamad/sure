require "test_helper"

# Gold and silver entered by weight, and the user's own choices on an asset.
class Zakat::GoldAssetsTest < ActiveSupport::TestCase
  include ZakatTestHelper

  setup do
    @user = users(:family_admin)
    @user.owned_accounts.update_all(status: "disabled")
    @gold = create_zakat_account(OtherAsset.new, balance: 5_000)
    # 100 USD a gram of pure gold, 2 USD of pure silver, whatever the date.
    Zakat::MetalPrice.stubs(:quote).with { |args| args[:profile]&.nisab_metal == "gold" }
      .returns(Zakat::MetalPrice::Quote.new(metal: "gold", per_gram: Money.new(100, "USD"), date: Date.current, source: :market))
    Zakat::MetalPrice.stubs(:quote).with { |args| args[:profile]&.nisab_metal == "silver" }
      .returns(Zakat::MetalPrice::Quote.new(metal: "silver", per_gram: Money.new(2, "USD"), date: Date.current, source: :market))
  end

  test "values gold by its pure grams at the price of the date, not the stored value" do
    track(metal_type: "gold_21", weight_grams: 100)

    line = assessment.lines.first

    assert_equal "gold_silver", line.category
    assert_equal :zakatable, line.status
    assert_equal Money.new(8_750, "USD"), line.counted # 100 g × 87.5% × 100
  end

  test "values silver with its own price" do
    track(metal_type: "silver_925", weight_grams: 1_000)

    assert_equal Money.new(1_850, "USD"), assessment.lines.first.counted # 1000 g × 92.5% × 2
  end

  test "leaves worn jewelry out unless the user counts it" do
    track(metal_type: "gold_18", weight_grams: 20, personal_jewelry: true)

    assert_equal "jewelry_worn", assessment.lines.first.category
    assert_equal :exempt, assessment.lines.first.status

    assessment = Zakat::Assessment.new(user: @user, profile: Zakat::Profile.new(include_worn_jewelry: true))
    assert_equal Money.new(1_500, "USD"), assessment.lines.first.counted # 20 g × 75% × 100
  end

  test "applies the zakatable percentage" do
    track(metal_type: "gold_24", weight_grams: 10, zakatable_percentage: 50)

    assert_equal Money.new(BigDecimal("499.5"), "USD"), assessment.lines.first.counted # 10 g × 99.9% × 100 × 50%
  end

  test "leaves an asset out when the user excludes it or has already paid its Zakat" do
    track(metal_type: "gold_24", weight_grams: 10, include_in_zakat: false)
    assert_equal :excluded_by_user, assessment.lines.first.status

    track(metal_type: "gold_24", weight_grams: 10, include_in_zakat: true, already_paid: true)
    assert_equal :already_paid, assessment.lines.first.status
    assert assessment.lines.first.counted.zero?
  end

  test "unticking Track for Zakat removes the details" do
    track(metal_type: "gold_24", weight_grams: 10)

    Zakat::AssetDetails.new(user: @user, account: @gold).save(ActionController::Parameters.new(track: "0"))

    assert_nil Zakat::Classification.find_by(user: @user, account: @gold)
  end

  test "requires a weight for a metal type" do
    assert_not Zakat::AssetDetails.new(user: @user, account: @gold).save(ActionController::Parameters.new(track: "1", metal_type: "gold_24").permit!)
  end

  private
    def track(**attributes)
      params = ActionController::Parameters.new(attributes.merge(track: "1").transform_values(&:to_s)).permit!
      assert Zakat::AssetDetails.new(user: @user, account: @gold).save(params)
    end

    def assessment
      Zakat::Assessment.new(user: @user, profile: Zakat::Profile.new)
    end
end
