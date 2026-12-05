module ZakatHelper
  STATUS_TONES = {
    zakatable: :success,
    debt_deducted: :info,
    exempt: :neutral,
    debt_ignored: :neutral,
    excluded_by_user: :neutral,
    already_paid: :neutral,
    needs_info: :warning,
    fiqh_review: :warning,
    missing_rate: :warning,
    no_history: :warning,
    not_supported: :error
  }.freeze

  # Only rules whose published source says what the calculator does are linked.
  SOURCES = {
    nisab: "https://www.darifta.ps/fatawa/showfatwa.php?subfatwa=%D8%AA%D9%82%D8%AF%D9%8A%D8%B1+%D9%86%D8%B5%D8%A7%D8%A8+%D8%B2%D9%83%D8%A7%D8%A9+%D8%A7%D9%84%D9%86%D9%82%D9%88%D8%AF",
    missed_years: "https://nzf.org.uk/knowledge/will-an-outstanding-zakat-debt-be-deductible-when-calculating-my-zakat-for-this-year/",
    shares: "https://iifa-aifi.org/en/32294.html",
    jewelry: "https://www.aliftaa.jo/fatwa/525/"
  }.freeze

  RULES = %i[
    nisab rate hawl missed_years debts shares long_term_shares receivables deposits retirement insurance bonds
    jewelry joint exempt scope
  ].freeze

  # Today's price of a gram of pure gold and silver in the currency, for the asset
  # form to turn a weight into a value. A metal with no price is left out.
  def zakat_gram_prices(currency)
    Zakat::NISAB_GRAMS.keys.index_with do |metal|
      Zakat::MetalPrice.quote(date: Date.current, currency: currency, profile: Zakat::Profile.new(nisab_metal: metal))&.per_gram&.amount&.to_f
    end.compact.symbolize_keys
  end

  # Isolated left-to-right, so a numeric date keeps its order inside Arabic text.
  def zakat_date(date)
    "⁦#{format_date(date)}⁩"
  end

  def zakat_status_tone(status)
    STATUS_TONES.fetch(status)
  end

  # Why the line was counted, left out or deducted.
  def zakat_line_reason(line)
    # A property with facts is decided by its own classifier, with its own reason.
    if (result = line.classification&.property_result)
      return t("zakat_property.reasons.#{result.case_key}")
    end

    case line.status
    when :needs_info
      t("zakat.reasons.needs_category")
    when :missing_rate, :no_history, :debt_ignored, :debt_deducted, :excluded_by_user, :already_paid
      t("zakat.reasons.#{line.status}")
    else
      t("zakat.reasons.#{zakat_reason_key(line)}")
    end
  end

  # A counted line of a category that is normally left out has its own reason.
  def zakat_reason_key(line)
    return line.category unless line.status == :zakatable

    { "jewelry_worn" => "jewelry_counted", "long_term" => "long_term_cash" }.fetch(line.category, line.category)
  end

  def zakat_category_options(account)
    Zakat::Classification.allowed_categories_for(account).map { |category| [ t("zakat.categories.#{category}"), category ] }
  end

  def zakat_rate(profile)
    number_to_percentage(profile.rate * 100, precision: 3, strip_insignificant_zeros: true)
  end

  def zakat_calendar_options
    Zakat::CALENDARS.keys.map { |calendar| [ t("zakat.calendar_options.#{calendar}"), calendar ] }
  end

  def zakat_metal_options
    Zakat::NISAB_GRAMS.map { |metal, grams| [ t("zakat.metal_options.#{metal}", grams: grams), metal ] }
  end
end
