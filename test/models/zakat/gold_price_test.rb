require "test_helper"
require "ostruct"

class Zakat::GoldPriceTest < ActiveSupport::TestCase
  test "prefers the price the user entered" do
    profile = Zakat::Profile.new(manual_gold_price: 120, manual_gold_price_currency: "USD")
    Provider::Registry.expects(:for_concept).never

    quote = Zakat::GoldPrice.quote(date: Date.current, currency: "USD", profile: profile)

    assert_equal :manual, quote.source
    assert_equal Money.new(120, "USD"), quote.per_gram
  end

  test "derives the gram price from the ounce price" do
    price = OpenStruct.new(price: Zakat::GoldPrice::GRAMS_PER_TROY_OUNCE * 100, currency: "USD", date: Date.current)
    stub_provider(OpenStruct.new(success?: true, data: price))

    quote = Zakat::GoldPrice.quote(date: Date.current, currency: "USD")

    assert_equal :market, quote.source
    assert_equal Money.new(100, "USD"), quote.per_gram
  end

  test "returns nothing when the provider fails" do
    stub_provider(OpenStruct.new(success?: false, data: nil))

    assert_nil Zakat::GoldPrice.quote(date: Date.current, currency: "USD")
  end

  test "falls back to a recent price when the provider fails" do
    Rails.stubs(:cache).returns(ActiveSupport::Cache::MemoryStore.new)
    price = OpenStruct.new(price: Zakat::GoldPrice::GRAMS_PER_TROY_OUNCE * 100, currency: "USD", date: Date.current - 1)
    stub_provider(OpenStruct.new(success?: true, data: price))
    Zakat::GoldPrice.quote(date: Date.current - 1, currency: "USD")
    stub_provider(OpenStruct.new(success?: false, data: nil))

    quote = Zakat::GoldPrice.quote(date: Date.current, currency: "USD")

    assert_equal Money.new(100, "USD"), quote.per_gram
    assert_equal Date.current - 1, quote.date
    assert_nil Zakat::GoldPrice.quote(date: Date.current + 30, currency: "USD")
  end

  private
    def stub_provider(response)
      provider = mock
      provider.stubs(:fetch_security_price).returns(response)
      registry = mock
      registry.stubs(:get_provider).returns(provider)
      Provider::Registry.stubs(:for_concept).with(:securities).returns(registry)
    end
end
