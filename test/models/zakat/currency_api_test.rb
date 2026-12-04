require "test_helper"

class Zakat::CurrencyApiTest < ActiveSupport::TestCase
  test "reads the ounce price of a past day" do
    date = Date.new(2026, 9, 20)
    stub_request(:get, primary_url("2026-09-20", "xau")).to_return(body: body(date, "xau", 4380.5))

    price = Zakat::CurrencyApi.ounce_price("gold", date)

    assert_equal({ amount: BigDecimal("4380.5"), currency: "USD", date: date }, price)
  end

  test "asks for the latest file for today and tries the second host" do
    stub_request(:get, primary_url("latest", "xag")).to_return(status: 503)
    stub_request(:get, "https://latest.currency-api.pages.dev/v1/currencies/xag.json")
      .to_return(body: body(Date.current, "xag", 45.8))

    assert_equal BigDecimal("45.8"), Zakat::CurrencyApi.ounce_price("silver", Date.current)[:amount]
  end

  test "returns nothing when no host gives a price" do
    stub_request(:get, /currency-api/).to_return(body: "not json")

    assert_nil Zakat::CurrencyApi.ounce_price("gold", Date.current)
  end

  private
    def primary_url(version, code)
      "https://cdn.jsdelivr.net/npm/@fawazahmed0/currency-api@#{version}/v1/currencies/#{code}.json"
    end

    def body(date, code, usd)
      { date: date.iso8601, code => { usd: usd } }.to_json
    end
end
