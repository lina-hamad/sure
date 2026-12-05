# Zakat

The **Zakat** page (`/zakat`) shows each user the Zakat expected on the accounts they own, how every amount was reached, and what could not be calculated.

It is a calculation aid, not a religious ruling. It supports a limited set of cases and says so when it cannot decide. Ask a qualified scholar about your own situation.

## Using it

The page shows the amount first, with one sentence saying why. Below it, **To make this accurate** lists only what is still missing: the date and any account that cannot be counted yet. How the amount was calculated, the other accounts, the monthly view, settings and rules open on demand.

1. Enter the date you last paid Zakat. If you have never paid, enter the date your wealth first reached the nisab.
2. Make your choices: gold or silver nisab (gold by default), whether to deduct your debts in full (off), whether to count worn jewelry (off).
3. Complete the accounts marked **Needs information**.
The gold and silver price always comes from the market. Users cannot type their own, so nobody can move their nisab.

## The calculation

```
net zakatable wealth = zakatable assets − all debts, if you chose to deduct them            (never below 0)
nisab                = 85 g × price of 1 g of gold, or 595 g × price of 1 g of silver
Zakat                = net zakatable wealth × 2.5% (Gregorian year: 2.577%)               (0 if below the nisab)
```

Amounts are read from Sure's daily account balances on the assessment date and converted to the family currency with the exchange rate for that date. A negative balance counts as zero.

### Which date is assessed

A lunar year is taken as 354 days; a user who counts a Gregorian year gets 365 days and 2.577%. It is counted from the last payment date or the date the wealth reached the nisab, whichever is later.

Nothing is due for a completed year whose first day was below the nisab. Only the first and last day are checked.

| Situation | Date assessed | What the page shows |
|---|---|---|
| No date entered | Today | Estimate if Zakat were due today |
| First year still running | Today | Estimate, with the date the year completes |
| One or more years completed | The latest anniversary | Amount for that year and the next date |

### Unpaid earlier years

Every year completed since the date entered counts as unpaid. When there is more than one, the page lists each with its closing date, net zakatable wealth, nisab and Zakat, and shows the total.

- Each year is read from the balances on its own first and last day, with the metal price of its last day.
- A year with no balance record on its first or last day, or no metal price, is shown as **Unknown** and the total is marked as not final. It is never treated as zero.
- At most 10 earlier years are calculated; the page says how many older ones were left out.
- The unpaid Zakat of earlier years comes off the wealth before a later year is calculated and its nisab checked, whatever the choice for other debts. Scholars differ; the page also shows the total without this deduction.

### The hawl line

A chart of net zakatable wealth across the year being assessed, every 14 days, against the nisab. It says whether the year began and ended above the nisab (the rule) and how many times the wealth dipped below it in between (for information; dips do not break the year). It loads after the rest of the page.

### The booklet

A round book button on the Zakat and My Assets pages opens a short booklet that explains the basics, two facing pages at a time. Its text is in `config/locales/views/zakat_booklet/` and follows the rules above. It has not yet been reviewed by a scholar.

### Monthly view

For each of the last 12 month ends that has a balance record, the page shows net zakatable wealth and 2.5% of it, compared with the same nisab as the headline figure. It is an estimate for planning. Zakat on money is not a monthly obligation.

## How accounts count

| Account | Default | Choices |
|---|---|---|
| Cash (checking, savings, money market) | Zakatable | Term deposit, guarantee, undivided inheritance, not supported |
| Certificate of deposit | Term deposit (not counted) | Same as cash |
| Health savings | Needs information | Same as cash |
| Crypto | Zakatable at market value | Not supported |
| Investment: gold, gold ETF, gold fund | Zakatable | Any investment choice |
| Investment: retirement and pension | Retirement (not counted) | Any investment choice |
| Investment: life insurance, assurance vie | Life insurance (not counted) | Any investment choice |
| Investment: bonds and savings certificates | Bond (not counted) | Any investment choice |
| Investment: fixed and recurring deposits (India) | Term deposit (not counted) | Any investment choice |
| Investment: sovereign gold bond | Not supported | Any investment choice |
| Other investments (brokerage, funds, ...) | Needs information | Trading (counted), long-term (the shares are not counted; cash left uninvested in the account is), gold or silver, and the rows above |
| Property, vehicle | Needs information | Own use or rented (not counted), held for sale or investment (counted), undivided inheritance |
| Other asset | Needs information | Gold or silver, trade goods (counted); worn jewelry (your choice); money owed to you, guarantee, undivided inheritance, own use (not counted) |
| Credit card, loan, other liability | Not deducted | If you choose to deduct debts, every debt is deducted in full |

An account that cannot be counted is never silently treated as zero. It is listed with its reason, and the page warns that the result is incomplete when it is waiting for information, has no balance record on the assessment date, or has no exchange rate.

The page also warns when you hold:

- a bond or term deposit: dispose of all interest, giving 2.5% of it is not enough;
- life insurance: not counted until received, and check the policy with a scholar;
- long-term shares or funds: check that the company or fund pays its Zakat.

## Rules and sources

Unless marked as research, the choices below were made by the team's religious consultant (a holder of a Zakat certificate), answering a written list of questions on 2026-12-04. In each question the first option was the view of the International Zakat Organization (izakat.org) or the closest to it; its texts were not re-checked for this document. Published sources are linked only where they say what the calculator does.

| Rule | Basis |
|---|---|
| Nisab: 85 g of gold by default, 595 g of silver by choice | Consultant. Gold: [Palestinian Dar al-Ifta, fatwa 886](https://www.darifta.ps/fatawa/showfatwa.php?subfatwa=%D8%AA%D9%82%D8%AF%D9%8A%D8%B1+%D9%86%D8%B5%D8%A7%D8%A8+%D8%B2%D9%83%D8%A7%D8%A9+%D8%A7%D9%84%D9%86%D9%82%D9%88%D8%AF) |
| Debts not deducted by default; the user can choose to deduct all of them in full | Consultant: "offer both: not deducted, or deducted in full" |
| Trading shares count at market value | [IIFA resolution 28](https://iifa-aifi.org/en/32294.html) |
| Long-term shares and funds: Zakat is on the company, not the holder | Consultant. **Differs from** [IIFA resolution 121](https://iifa-aifi.org/en/32840.html) |
| Cash left uninvested in an investment account counts, even in a long-term account | Agreed point 24, which the consultant did not object to |
| Money owed to you is not counted until received | Consultant. **Differs from** [IIFA resolution 1](https://iifa-aifi.org/en/32192.html), which counts collectable debts yearly |
| Term deposits are not counted | Consultant. Other bodies count them |
| Bonds not counted; all interest disposed of | Consultant |
| Retirement and life insurance not counted until received | Consultant |
| Crypto counted like money | Consultant; [SeekersGuidance](https://seekersguidance.org/answers/zakat/is-zakat-payable-on-cryptocurrencies/) |
| Worn jewelry not counted by default | Consultant; [Jordanian Iftaa, fatwa 525](https://www.aliftaa.jo/fatwa/525/) (scholars differ) |
| Savings kept for a need are counted | Consultant |
| Deposits held as guarantee are not counted | Consultant |
| Undivided inheritance is not counted until divided | Consultant |
| A joint account is treated as one wealth | Consultant |
| The nisab is checked on the first and last day of the year; dips in between are ignored | Consultant |
| The whole balance on the anniversary counts, including money gained during the year | Consultant |
| Every missed year is still due and calculated on its own | Research: [IslamQA 69940](https://islamqa.info/ar/answers/69940), [NZF](https://nzf.org.uk/knowledge/what-if-i-missed-a-number-of-years-of-zakat). **Not yet reviewed by the consultant** |
| Unpaid Zakat of earlier years is deducted before a later year is calculated | Research adopted by the team, **not yet reviewed by the consultant**: [NZF](https://nzf.org.uk/knowledge/will-an-outstanding-zakat-debt-be-deductible-when-calculating-my-zakat-for-this-year/), [SeekersGuidance (Hanafi)](https://seekersguidance.org/answers/hanafi-fiqh/how-do-i-pay-zakat-from-previous-years/), [Hanafi answer on IslamQA.org](https://islamqa.org/hanafi/themufti/153477/how-does-a-person-deduct-ones-debts-and-liabilities-when-calculating-missed-zakaat-for-previous-years/). [Others hold](https://almaal.org/delaying-zakat) that it is not deducted; that total is shown too |
| 2.5% for a Hijri year, 2.577% for a Gregorian year | Agreed points the consultant did not object to |
| Home and private car not counted; property for sale or investment counted | Team decision with the consultant |

Following the consultant gives a lower amount than the linked IIFA resolutions for long-term shares, receivables and term deposits.

## Assumptions

- The lunar year is 354 days. The Hijri calendar itself is not used.
- Wealth gained during the year is counted with the rest on the anniversary.
- The balance of a savings or checking account is treated as wholly owned and lawful.
- A joint account is counted in full for the user who owns it in Sure. The other holder should not count it again.
- A classification and your choices apply to every date shown, including earlier years.
- Gold funds and ETFs count like gold. The consultant was not certain of this one.

## Gold and silver prices, exchange rates

- The market price comes first from **Sure's own exchange rates**, where gold and silver are the currencies XAU and XAG (one troy ounce each). This is the same rate source Sure converts every account with, it gives the price straight in the family currency, and the rates are stored for past dates. The latest rate of the last 3 days is used, as markets close at weekends. Not every provider covers metals: Yahoo Finance and Twelve Data do, Frankfurter (European Central Bank rates) does not.
- If Sure's provider has no metal price, the price is USD per troy ounce divided by 31.1034768, from the open [currency-api](https://github.com/fawazahmed0/exchange-api) dataset (CC0, no key, updated daily, past days kept), read from its CDN or its second host. It is a community project, not an official quote. Only the date and the metal are sent.
- If it does not answer, Yahoo Finance's `GC=F` (gold) or `SI=F` (silver) COMEX front-month future is used. Yahoo's interface is unofficial and rate limited, and a future can differ from the spot price.
- Neither figure is a local retail or official price.
- A fetched price is cached for 12 hours. If both sources fail, a price up to 7 days old is used and shown with its date. With none available, the amount due is shown as unknown.
- Users cannot enter their own price. Only the demo family pins a fixed price (130 USD a gram of gold), so its figures do not move with the market.
- Exchange rates come from the instance's configured provider. Not every provider covers every currency; set `EXCHANGE_RATE_PROVIDER=yahoo_finance` for currencies such as JOD.

## Privacy and permissions

- Only accounts the signed-in user **owns** are assessed. Accounts shared with them are excluded.
- Only the owner can change how an account counts. A request for any other account returns *not found*.
- Zakat settings belong to the user, not the family. Other family members do not see them.
- Amounts follow Sure's privacy mode.

## Updates after changes

No Zakat result is stored. Each page load reads the current balances, so adding, editing, deleting or importing transactions changes the result, including earlier months, once Sure has recalculated the account balances.

## Not supported

- Crops, fruit, livestock, mined resources and buried treasure.
- Zakat of companies, and Zakat al-Fitr.
- Sold trade goods: Sure does not record their cost, so sale proceeds count as part of the cash they were paid into.
- Calculating, separating or purifying interest.
- Gold or silver held by weight or karat (enter its value as an account).
- Whether the company or fund behind a long-term holding actually pays Zakat.
- Recording payments. A year is treated as paid only through the date you last paid.
- Restarting a missed year from the day the wealth reached the nisab again; the same anniversaries are kept.
- More than 10 earlier years.
- Languages other than English and Arabic.

## Known limit: long-term accounts without recorded purchases

Only the uninvested cash of a long-term account counts. Sure knows which part is invested from the recorded trades. When an investment account is entered as a value only, with no share purchases, Sure treats the whole value as cash, so **all of it is counted** although it was marked long term. Record the purchases to separate the shares.

## Open questions

- What a long-term holder owes if the company does not pay Zakat.
- Whether the principal of a bond is zakatable (the calculator leaves it out).
- How heirs should pay on an undivided inheritance.
- How to treat sold trade goods: the team's view is that Zakat is on the profit, which the calculator cannot yet separate.

## Demo

`bin/rails demo_data:zakat` creates a sample family. See [zakat-demo.md](zakat-demo.md).

## For developers

Architecture, design decisions and security: [zakat-architecture.md](zakat-architecture.md).

| Part | Location |
|---|---|
| Rule constants | `app/models/zakat.rb` |
| One date's position | `app/models/zakat/assessment.rb` |
| Account categories and defaults | `app/models/zakat/classification.rb` |
| Zakat year | `app/models/zakat/hawl.rb` |
| Gold and silver price | `app/models/zakat/metal_price.rb`, `app/models/zakat/currency_api.rb` |
| Page data, including months | `app/models/zakat/report.rb` |
| The hawl line (chart) | `app/models/zakat/timeline.rb`, `app/views/zakat/_timeline.html.erb` |
| Tables | `zakat_profiles`, `zakat_classifications` |
| Tests | `test/models/zakat/`, `test/controllers/zakat_controller_test.rb` |

Run `bin/rails db:migrate` after pulling these changes.
