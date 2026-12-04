# Price of one gram of pure gold in a given currency, used for the nisab.
# The market figure is the COMEX front-month future (USD per troy ounce), which
# can differ from the spot price; a user's own figure takes precedence.
class Zakat::GoldPrice
  SYMBOL = "GC=F"
  GRAMS_PER_TROY_OUNCE = BigDecimal("31.1034768")
  PROVIDER = :yahoo_finance
  LAST_PRICE_CACHE_KEY = "zakat/gold_price/last"
  # Oldest price shown in place of one the provider cannot deliver right now.
  FALLBACK_DAYS = 7

  Quote = Data.define(:per_gram, :date, :source)

  class << self
    # Returns nil when no price can be determined.
    def quote(date:, currency:, profile: nil)
      if profile&.manual_gold_price
        manual_quote(profile, date: date, currency: currency)
      else
        market_quote(date: date, currency: currency)
      end
    rescue Money::ConversionError
      nil
    end

    private
      def manual_quote(profile, date:, currency:)
        price = Money.new(profile.manual_gold_price, profile.manual_gold_price_currency.presence || currency)

        Quote.new(per_gram: price.exchange_to(currency, date: date), date: date, source: :manual)
      end

      def market_quote(date:, currency:)
        price = fetch_ounce_price(date)
        return nil unless price

        per_gram = Money.new(price[:amount] / GRAMS_PER_TROY_OUNCE, price[:currency])

        Quote.new(per_gram: per_gram.exchange_to(currency, date: price[:date]), date: price[:date], source: :market)
      end

      def fetch_ounce_price(date)
        Rails.cache.fetch([ "zakat/gold_price", date ], expires_in: 12.hours, skip_nil: true) do
          request_ounce_price(date)
        end || last_known_price(date)
      end

      def request_ounce_price(date)
        provider = Provider::Registry.for_concept(:securities).get_provider(PROVIDER)
        response = provider&.fetch_security_price(symbol: SYMBOL, date: date)
        return nil unless response&.success? && response.data&.price.to_d.positive?

        price = { amount: response.data.price.to_d, currency: response.data.currency, date: response.data.date.to_date }
        Rails.cache.write(LAST_PRICE_CACHE_KEY, price, expires_in: FALLBACK_DAYS.days)
        price
      end

      def last_known_price(date)
        price = Rails.cache.read(LAST_PRICE_CACHE_KEY)
        price if price && price[:date].between?(date - FALLBACK_DAYS, date)
      end
  end
end
