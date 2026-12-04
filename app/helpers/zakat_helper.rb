module ZakatHelper
  STATUS_TONES = {
    zakatable: :success,
    debt_deducted: :info,
    exempt: :neutral,
    debt_deferred: :neutral,
    needs_info: :warning,
    missing_rate: :warning,
    no_history: :warning,
    not_supported: :error
  }.freeze

  SOURCES = {
    nisab: "https://www.darifta.ps/fatawa/showfatwa.php?subfatwa=%D8%AA%D9%82%D8%AF%D9%8A%D8%B1+%D9%86%D8%B5%D8%A7%D8%A8+%D8%B2%D9%83%D8%A7%D8%A9+%D8%A7%D9%84%D9%86%D9%82%D9%88%D8%AF",
    debts: "https://www.darifta.ps/fatawa/showfatwa.php?subfatwa=%D8%AD%D9%83%D9%85+%D8%B2%D9%83%D8%A7%D8%A9+%D8%A7%D9%84%D9%85%D8%A7%D9%84+%D8%A7%D9%84%D9%85%D8%AE%D8%AA%D9%84%D8%B7",
    shares: "https://iifa-aifi.org/en/32294.html",
    long_term_shares: "https://iifa-aifi.org/en/32840.html",
    receivables: "https://iifa-aifi.org/en/32192.html",
    jewelry: "https://www.aliftaa.jo/fatwa/525/"
  }.freeze

  def zakat_status_tone(status)
    STATUS_TONES.fetch(status)
  end

  # Why the line was counted, left out or deducted.
  def zakat_line_reason(line)
    case line.status
    when :needs_info
      line.category == "debt_due" ? t("zakat.reasons.needs_due_amount") : t("zakat.reasons.needs_category")
    when :missing_rate, :no_history
      t("zakat.reasons.#{line.status}")
    else
      t("zakat.reasons.#{line.category}", percentage: number_to_percentage(line.classification&.zakatable_percentage || 0, precision: 0))
    end
  end

  def zakat_category_options(account)
    Zakat::Classification.allowed_categories_for(account).map { |category| [ t("zakat.categories.#{category}"), category ] }
  end
end
