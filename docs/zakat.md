# Zakat

The **Zakat** page (`/zakat`) shows each user the Zakat expected on the accounts they own, how every amount was reached, and what could not be calculated.

It is a calculation aid, not a religious ruling. It supports a limited set of cases and says so when it cannot decide. Ask a qualified scholar about your own situation.

## Using it

1. Enter the date you last paid Zakat. If you have never paid, enter the date your wealth first reached the nisab.
2. Complete the accounts marked **Needs information** (what a property, vehicle or investment is for, and how much of a loan is payable now).
3. Optionally enter your own price for one gram of 24k gold, for example the figure your local fatwa authority uses.

## The calculation

```
net zakatable wealth = zakatable assets − debts payable now   (never below 0)
nisab                = 85 g × price of 1 g of pure gold
Zakat                = net zakatable wealth × 2.5%            (0 if below the nisab)
```

Amounts are read from Sure's daily account balances on the assessment date and converted to the family currency with the exchange rate for that date. A negative balance counts as zero.

### Which date is assessed

A lunar year is taken as 354 days, counted from the last payment date, or from the date the nisab was first reached.

| Situation | Date assessed | What the page shows |
|---|---|---|
| No date entered | Today | Estimate if Zakat were due today |
| First year still running | Today | Estimate, with the date the year completes |
| One or more years completed | The latest anniversary | Amount for that year and the next date |

If more than one year has completed, only the latest is calculated and the page says how many others were not.

### Monthly view

For each of the last 12 month ends, the page shows net zakatable wealth and 2.5% of it, compared with the same nisab as the headline figure. It is an estimate for planning. Zakat on money is not a monthly obligation.

## How accounts count

| Account | Default | Choices |
|---|---|---|
| Cash (checking, savings, cash, CD, money market) | Zakatable | Not supported |
| Health savings (cash) | Needs information | Cash, not supported |
| Crypto | Zakatable at market value | Not supported |
| Investment: gold, gold ETF, gold fund | Zakatable | Trading, long-term, not supported |
| Investment: retirement, insurance, interest-bearing | Not supported | Trading, long-term, gold, not supported |
| Other investments | Needs information | Held for trading (full value), long-term (value × zakatable %), gold or silver, not supported |
| Property, vehicle | Needs information | Own use (exempt), rented (asset exempt), held for sale (zakatable) |
| Other asset | Needs information | Gold or silver, trade goods, receivable, doubtful receivable, own use, not supported |
| Credit card | Whole balance deducted | Amount payable now, or nothing payable |
| Loan, other liability | Needs information | Amount payable now (deducted), or nothing payable |

An account that cannot be counted is never silently treated as zero. It is listed with its reason, and the page warns that the result is incomplete when it is waiting for information, has no balance record on the assessment date, or has no exchange rate.

## Rules and sources

| Rule | Source |
|---|---|
| Nisab for money measured by 85 g of gold | [Palestinian Dar al-Ifta, fatwa 886](https://www.darifta.ps/fatawa/showfatwa.php?subfatwa=%D8%AA%D9%82%D8%AF%D9%8A%D8%B1+%D9%86%D8%B5%D8%A7%D8%A8+%D8%B2%D9%83%D8%A7%D8%A9+%D8%A7%D9%84%D9%86%D9%82%D9%88%D8%AF) |
| Only debts payable now are deducted | [Palestinian Dar al-Ifta, fatwa 891](https://www.darifta.ps/fatawa/showfatwa.php?subfatwa=%D8%AD%D9%83%D9%85+%D8%B2%D9%83%D8%A7%D8%A9+%D8%A7%D9%84%D9%85%D8%A7%D9%84+%D8%A7%D9%84%D9%85%D8%AE%D8%AA%D9%84%D8%B7), quoting Supreme Fatwa Council resolution 2/95 |
| Receivables from a solvent debtor count yearly; doubtful ones once received | [International Islamic Fiqh Academy (IIFA), resolution 1](https://iifa-aifi.org/en/32192.html) |
| Trading shares count at market value | [IIFA resolution 28](https://iifa-aifi.org/en/32294.html) |
| Long-term shares count by the company's zakatable assets | [IIFA resolution 121](https://iifa-aifi.org/en/32840.html) |
| Jewelry in personal use is not counted | [Jordanian Iftaa, fatwa 525](https://www.aliftaa.jo/fatwa/525/) (scholars differ) |
| The nisab is checked when the year completes | [Hanafi view](https://islamqa.org/hanafi/islamicportal/175831/wealth-decreases-to-less-than-nisab-during-the-year/); [others require it all year](https://islamqa.info/en/answers/128168) |

The following rest on weaker or unverified references, and should be confirmed by a scholar:

- Crypto treated like money: [SeekersGuidance](https://seekersguidance.org/answers/zakat/is-zakat-payable-on-cryptocurrencies/).
- Rented property exempt while the rent is zakatable: an IIFA resolution [quoted second-hand](https://shamela.ws/book/894/8358).
- Retirement funds, left unsupported because rulings depend on access and ownership: [Darul Iftaa Birmingham](https://daruliftabirmingham.co.uk/home/?p=31002).
- Bonds and interest-bearing products, left unsupported: [Dorar](https://dorar.net/feqhia/2215).

The rules combine positions from more than one body and school. They were chosen to be explainable from the data Sure holds.

## Assumptions

- The lunar year is 354 days. The Hijri calendar itself is not used.
- The nisab uses gold, not silver.
- Wealth gained during the year is counted with the rest on the anniversary.
- The balance of a savings or checking account is treated as wholly owned and lawful.
- The amount payable now on a loan is the figure you enter. It is applied to every date shown, including past months.
- A classification applies to the whole account and to every date shown.

## Gold price and exchange rates

- The market price is Yahoo Finance's `GC=F`, the COMEX front-month future in USD per troy ounce, divided by 31.1034768. It can differ from the spot price and from local retail or official figures. Yahoo's interface is unofficial and rate limited.
- A fetched price is cached for 12 hours. If the provider fails, a price up to 7 days old is used and shown with its date. With none available, the amount due is shown as unknown.
- A price you enter replaces the market price for every date shown.
- Exchange rates come from the instance's configured provider. Not every provider covers every currency; set `EXCHANGE_RATE_PROVIDER=yahoo_finance` for currencies such as JOD.

## Privacy and permissions

- Only accounts the signed-in user **owns** are assessed. Accounts shared with them are excluded, because they are someone else's wealth.
- Only the owner can change how an account counts. A request for any other account returns *not found*.
- Zakat settings belong to the user, not the family. Other family members do not see them.
- Amounts follow Sure's privacy mode.

## Updates after changes

No Zakat result is stored. Each page load reads the current balances, so adding, editing, deleting or importing transactions changes the result, including earlier months, once Sure has recalculated the account balances.

## Not supported

- Crops, fruit, livestock, mined resources and buried treasure.
- Zakat of companies, and Zakat al-Fitr.
- Retirement and pension funds, life insurance, bonds, deposits and other interest-bearing products (listed, not calculated).
- Separating or purifying interest or other unlawful income.
- The silver nisab, and gold or silver held by weight or karat (enter its value as an account).
- Checking that wealth stayed above the nisab throughout the year.
- Recording payments, or calculating several missed years.
- Joint ownership of an account.
- Languages other than English.

## Open questions

- Whether shares held for long-term investment should be exempt altogether rather than counted by the company's zakatable assets.
- Whether all debts, rather than only those payable now, should be deducted in some cases.
- What to advise about the principal and the interest of bonds and interest-bearing products.

## For developers

| Part | Location |
|---|---|
| Rule constants | `app/models/zakat.rb` |
| One date's position | `app/models/zakat/assessment.rb` |
| Account categories and defaults | `app/models/zakat/classification.rb` |
| Lunar year | `app/models/zakat/hawl.rb` |
| Gold price | `app/models/zakat/gold_price.rb` |
| Page data, including months | `app/models/zakat/report.rb` |
| Tables | `zakat_profiles`, `zakat_classifications` |
| Tests | `test/models/zakat/`, `test/controllers/zakat_controller_test.rb` |

Run `bin/rails db:migrate` after pulling these changes.
