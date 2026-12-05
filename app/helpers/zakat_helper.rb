module ZakatHelper
  STATUS_TONES = {
    zakatable: :success,
    debt_deducted: :info,
    exempt: :neutral,
    debt_deferred: :neutral,
    debt_ignored: :neutral,
    needs_info: :warning,
    missing_rate: :warning,
    no_history: :warning,
    not_supported: :error
  }.freeze

  # Only rules whose published source says what the calculator does are linked.
  SOURCES = {
    nisab: "https://www.darifta.ps/fatawa/showfatwa.php?subfatwa=%D8%AA%D9%82%D8%AF%D9%8A%D8%B1+%D9%86%D8%B5%D8%A7%D8%A8+%D8%B2%D9%83%D8%A7%D8%A9+%D8%A7%D9%84%D9%86%D9%82%D9%88%D8%AF",
    debts: "https://www.darifta.ps/fatawa/showfatwa.php?subfatwa=%D8%AD%D9%83%D9%85+%D8%B2%D9%83%D8%A7%D8%A9+%D8%A7%D9%84%D9%85%D8%A7%D9%84+%D8%A7%D9%84%D9%85%D8%AE%D8%AA%D9%84%D8%B7",
    missed_years: "https://nzf.org.uk/knowledge/will-an-outstanding-zakat-debt-be-deductible-when-calculating-my-zakat-for-this-year/",
    shares: "https://iifa-aifi.org/en/32294.html",
    jewelry: "https://www.aliftaa.jo/fatwa/525/"
  }.freeze

  RULES = %i[
    nisab rate hawl missed_years debts shares long_term_shares receivables deposits retirement insurance bonds
    jewelry joint exempt scope
  ].freeze

  # Isolated left-to-right, so a numeric date keeps its order inside Arabic text.
  def zakat_date(date)
    "⁦#{format_date(date)}⁩"
  end

  def zakat_status_tone(status)
    STATUS_TONES.fetch(status)
  end

  # Why the line was counted, left out or deducted.
  def zakat_line_reason(line)
    case line.status
    when :needs_info
      line.category == "debt_due" ? t("zakat.reasons.needs_due_amount") : t("zakat.reasons.needs_category")
    when :missing_rate, :no_history, :debt_ignored
      t("zakat.reasons.#{line.status}")
    else
      key = line.category == "jewelry_worn" && line.status == :zakatable ? "jewelry_counted" : line.category
      t("zakat.reasons.#{key}")
    end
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
