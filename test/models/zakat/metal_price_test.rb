require "test_helper"
require "ostruct"

class Zakat::MetalPriceTest < ActiveSupport::TestCase
  # The open dataset and Yahoo are exercised below as fallbacks.
  setup do
    ExchangeRate.stubs(:find_or_fetch_rate).returns(nil)
    Zakat::CurrencyApi.stubs(:ounce_price).returns(nil)
  end

  test "takes the price from Sure's own exchange rates first, in the family currency" do
    ExchangeRate.stubs(:find_or_fetch_rate).with(from: "XAU", to: "JOD", date: Date.current)
      .returns(ExchangeRate.new(from_currency: "XAU", to_currency: "JOD", date: Date.current, rate: Zakat::MetalPrice::GRAMS_PER_TROY_OUNCE * 80))
    Zakat::CurrencyApi.expects(:ounce_price).never
    Provider::Registry.expects(:for_concept).never

    quote = Zakat::MetalPrice.quote(date: Date.current, currency: "JOD")

    assert_equal :market, quote.source
    assert_equal Money.new(80, "JOD"), quote.per_gram
  end

  test "uses Sure's latest silver rate from the last few days, as markets close at weekends" do
    rate = ExchangeRate.new(from_currency: "XAG", to_currency: "USD", date: Date.current - 2, rate: Zakat::MetalPrice::GRAMS_PER_TROY_OUNCE * 2)
    ExchangeRate.stubs(:find_or_fetch_rate).with(from: "XAG", to: "USD", date: Date.current - 2).returns(rate)

    quote = Zakat::MetalPrice.quote(date: Date.current, currency: "USD", profile: Zakat::Profile.new(nisab_metal: "silver"))

    assert_equal Money.new(2, "USD"), quote.per_gram
    assert_equal Date.current - 2, quote.date
  end

  test "falls back to the other sources when Sure's exchange-rate provider errors" do
    ExchangeRate.stubs(:find_or_fetch_rate).raises(StandardError, "provider down")
    Zakat::CurrencyApi.stubs(:ounce_price).returns({ amount: Zakat::MetalPrice::GRAMS_PER_TROY_OUNCE * 90, currency: "USD", date: Date.current })

    assert_equal Money.new(90, "USD"), Zakat::MetalPrice.quote(date: Date.current, currency: "USD").per_gram
  end

  test "takes the open dataset when Sure's exchange rates have no metal price" do
    Zakat::CurrencyApi.stubs(:ounce_price).with("gold", Date.current)
      .returns({ amount: Zakat::MetalPrice::GRAMS_PER_TROY_OUNCE * 120, currency: "USD", date: Date.current })
    Provider::Registry.expects(:for_concept).never

    quote = Zakat::MetalPrice.quote(date: Date.current, currency: "USD")

    assert_equal Money.new(120, "USD"), quote.per_gram
  end

  test "prefers the price the user entered" do
    profile = Zakat::Profile.new(manual_gold_price: 120, manual_gold_price_currency: "USD")
    Provider::Registry.expects(:for_concept).never

    quote = Zakat::MetalPrice.quote(date: Date.current, currency: "USD", profile: profile)

    assert_equal :manual, quote.source
    assert_equal Money.new(120, "USD"), quote.per_gram
  end

  test "derives the gram price from the ounce price" do
    stub_provider(success(ounce_price_for_gram(100, date: Date.current)))

    quote = Zakat::MetalPrice.quote(date: Date.current, currency: "USD")

    assert_equal "gold", quote.metal
    assert_equal :market, quote.source
    assert_equal Money.new(100, "USD"), quote.per_gram
  end

  test "asks for silver when the nisab is measured in silver" do
    provider = stub_provider(nil)
    provider.expects(:fetch_security_price).with(symbol: "SI=F", date: Date.current)
      .returns(success(ounce_price_for_gram(2, date: Date.current)))
    profile = Zakat::Profile.new(nisab_metal: "silver", manual_gold_price: 120)

    quote = Zakat::MetalPrice.quote(date: Date.current, currency: "USD", profile: profile)

    assert_equal "silver", quote.metal
    assert_equal Money.new(2, "USD"), quote.per_gram
  end

  test "returns nothing when the provider fails" do
    stub_provider(OpenStruct.new(success?: false, data: nil))

    assert_nil Zakat::MetalPrice.quote(date: Date.current, currency: "USD")
  end

  test "falls back to a recent price when the provider fails" do
    Rails.stubs(:cache).returns(ActiveSupport::Cache::MemoryStore.new)
    stub_provider(success(ounce_price_for_gram(100, date: Date.current - 1)))
    Zakat::MetalPrice.quote(date: Date.current - 1, currency: "USD")
    stub_provider(OpenStruct.new(success?: false, data: nil))

    quote = Zakat::MetalPrice.quote(date: Date.current, currency: "USD")

    assert_equal Money.new(100, "USD"), quote.per_gram
    assert_equal Date.current - 1, quote.date
    assert_nil Zakat::MetalPrice.quote(date: Date.current + 30, currency: "USD")
  end

  private
    def ounce_price_for_gram(per_gram, date:)
      OpenStruct.new(price: Zakat::MetalPrice::GRAMS_PER_TROY_OUNCE * per_gram, currency: "USD", date: date)
    end

    def success(data)
      OpenStruct.new(success?: true, data: data)
    end

    def stub_provider(response)
      provider = mock
      provider.stubs(:fetch_security_price).returns(response)
      registry = mock
      registry.stubs(:get_provider).returns(provider)
      Provider::Registry.stubs(:for_concept).with(:securities).returns(registry)
      provider
    end
end
