module ZakatTestHelper
  def create_zakat_account(accountable, balance:, user: @user, currency: "USD", subtype: nil, name: "#{accountable.class.name} #{SecureRandom.hex(3)}")
    accountable.subtype = subtype if subtype

    Account.create!(family: user.family, owner: user, name: name, balance: balance, currency: currency, accountable: accountable)
  end

  def record_balance(account, date:, amount:)
    account.balances.create!(date: date, currency: account.currency, balance: amount, start_cash_balance: amount)
  end

  # A manual metal price that puts the nisab at the given amount.
  def profile_with_nisab(user, nisab, metal: "gold")
    Zakat::Profile.new(:user_id => user.id, :nisab_metal => metal,
                       "manual_#{metal}_price" => BigDecimal(nisab) / Zakat::NISAB_GRAMS.fetch(metal),
                       "manual_#{metal}_price_currency" => user.family.currency)
  end

  def quote_for_nisab(user, nisab, metal: "gold")
    Zakat::MetalPrice.quote(date: Date.current, currency: user.family.currency, profile: profile_with_nisab(user, nisab, metal: metal))
  end
end
