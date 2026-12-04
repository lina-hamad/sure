# Daily metal prices from the open currency-api dataset
# (https://github.com/fawazahmed0/exchange-api, CC0). It needs no key, keeps past
# days, and asks callers to fall back to its second host. Only a date and a metal
# are sent.
class Zakat::CurrencyApi
  METAL_CODES = { "gold" => "xau", "silver" => "xag" }.freeze
  HOSTS = [
    "https://cdn.jsdelivr.net/npm/@fawazahmed0/currency-api@%{version}/v1/currencies/%{code}.json",
    "https://%{version}.currency-api.pages.dev/v1/currencies/%{code}.json"
  ].freeze
  TIMEOUT_SECONDS = 4

  class << self
    # { amount:, currency:, date: } for one troy ounce, or nil.
    def ounce_price(metal, date)
      code = METAL_CODES.fetch(metal)
      # Today's dated file may not be published yet.
      version = date >= Date.current ? "latest" : date.iso8601

      HOSTS.each do |host|
        price = request(format(host, version: version, code: code), code)
        return price if price
      end

      nil
    end

    private
      def request(url, code)
        response = Faraday.get(url) do |req|
          req.options.open_timeout = TIMEOUT_SECONDS
          req.options.timeout = TIMEOUT_SECONDS
        end
        return failed(url, "HTTP #{response.status}") unless response.success?

        body = JSON.parse(response.body)
        amount = body.dig(code, "usd").to_d
        return failed(url, "no price in the response") unless amount.positive?

        { amount: amount, currency: "USD", date: Date.iso8601(body.fetch("date")) }
      rescue Faraday::Error, JSON::ParserError, KeyError, ArgumentError, TypeError => e
        failed(url, "#{e.class}: #{e.message}")
      end

      def failed(url, reason)
        DebugLogEntry.capture(category: "provider_error", level: "warn", message: "Metal price request failed: #{reason}",
                              source: name, provider_key: "currency_api", metadata: { url: url })
        nil
      end
  end
end
