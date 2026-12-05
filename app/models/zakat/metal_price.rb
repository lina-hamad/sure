# Price of one gram of the nisab metal in a given currency. A fixed figure on the
# profile (only the demo family sets one) takes precedence. The market figure
# comes first from Sure's own exchange rates, where gold and silver are the
# currencies XAU and XAG (one troy ounce each), straight in the family currency.
# If the instance's provider does not cover them, it comes from Zakat::CurrencyApi,
# or else from Yahoo Finance's COMEX front-month future, which can differ from the
# spot price.
class Zakat::MetalPrice
  SYMBOLS = { "gold" => "GC=F", "silver" => "SI=F" }.freeze
  CURRENCY_CODES = { "gold" => "XAU", "silver" => "XAG" }.freeze
  # Markets close at weekends, so the latest rate can be a few days old.
  SURE_RATE_DAYS_BACK = 3
  GRAMS_PER_TROY_OUNCE = BigDecimal("31.1034768")
  PROVIDER = :yahoo_finance
  # Oldest price shown in place of one the provider cannot deliver right now.
  FALLBACK_DAYS = 7

  Quote = Data.define(:metal, :per_gram, :date, :source)

  class << self
    # The metal is the one the profile measures the nisab in, gold by default.
    # Returns nil when no price can be determined.
    def quote(date:, currency:, profile: nil)
      metal = profile&.nisab_metal || "gold"

      if profile && profile["manual_#{metal}_price"]
        manual_quote(profile, metal, date: date, currency: currency)
      else
        market_quote(metal, date: date, currency: currency)
      end
    rescue Money::ConversionError
      nil
    end

    # Forgets the cached price of the day so the next quote asks the provider again.
    def refresh(date:, currency:, profile: nil)
      Rails.cache.delete(cache_key(profile&.nisab_metal || "gold", currency, date))
    end

    private
      def cache_key(metal, currency, date)
        [ "zakat/metal_price", metal, currency, date ]
      end

      def manual_quote(profile, metal, date:, currency:)
        price = Money.new(profile["manual_#{metal}_price"], profile["manual_#{metal}_price_currency"].presence || currency)

        Quote.new(metal: metal, per_gram: price.exchange_to(currency, date: date), date: date, source: :manual)
      end

      def market_quote(metal, date:, currency:)
        price = fetch_ounce_price(metal, date, currency)
        return nil unless price

        per_gram = Money.new(price[:amount] / GRAMS_PER_TROY_OUNCE, price[:currency])

        Quote.new(metal: metal, per_gram: per_gram.exchange_to(currency, date: price[:date]), date: price[:date], source: :market)
      end

      def fetch_ounce_price(metal, date, currency)
        Rails.cache.fetch(cache_key(metal, currency, date), expires_in: 12.hours, skip_nil: true) do
          request_ounce_price(metal, date, currency)
        end || last_known_price(metal, date)
      end

      def request_ounce_price(metal, date, currency)
        sure_ounce_price(metal, date, currency) || other_ounce_price(metal, date)
      end

      # The open dataset or Yahoo, in USD. Remembered as the last known price.
      def other_ounce_price(metal, date)
        price = Zakat::CurrencyApi.ounce_price(metal, date) || yahoo_ounce_price(metal, date)
        Rails.cache.write(last_price_key(metal), price, expires_in: FALLBACK_DAYS.days) if price
        price
      end

      # One troy ounce in the family currency from Sure's exchange rates, the same
      # rates every account is converted with. Nil when the provider has none.
      def sure_ounce_price(metal, date, currency)
        code = CURRENCY_CODES.fetch(metal)

        (0..SURE_RATE_DAYS_BACK).each do |days_back|
          rate = ExchangeRate.find_or_fetch_rate(from: code, to: currency, date: date - days_back)
          return { amount: rate.rate.to_d, currency: currency, date: rate.date } if rate && rate.rate.to_d.positive?
        end

        nil
      rescue StandardError => e
        Rails.logger.warn("Zakat metal price from exchange rates failed: #{e.class}: #{e.message}")
        nil
      end

      def yahoo_ounce_price(metal, date)
        provider = Provider::Registry.for_concept(:securities).get_provider(PROVIDER)
        response = provider&.fetch_security_price(symbol: SYMBOLS.fetch(metal), date: date)
        return nil unless response&.success? && response.data&.price.to_d.positive?

        { amount: response.data.price.to_d, currency: response.data.currency, date: response.data.date.to_date }
      end

      def last_known_price(metal, date)
        price = Rails.cache.read(last_price_key(metal))
        price if price && price[:date].between?(date - FALLBACK_DAYS, date)
      end

      def last_price_key(metal)
        "zakat/metal_price/#{metal}/last"
      end
  end
end
