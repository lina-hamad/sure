# Zakat demo family and script

`bin/rails demo_data:zakat` creates a family that walks through the cases in [zakat.md](zakat.md), with over two lunar years of balances. Running it again replaces the family. It refuses to run in production. Code: `app/models/demo/zakat_generator.rb`; the figures below are locked by `test/models/demo/zakat_generator_test.rb`.

- **Amina** (admin): `zakat@example.com`
- **Omar** (member): `zakat-member@example.com`
- Password: `Demo::ZakatGenerator::PASSWORD`.
- Gold is entered at 130 USD a gram, so the nisab is **11,050 USD**. 1 EUR = 1.08 USD.

## Amina: 2,871 USD due

| Counted | USD |
|---|---:|
| Current account (salary in, expenses out) | 17,100 |
| Cash at home, savings for a wedding, joint account | 9,000 |
| Euro account (3,000 EUR) | 3,240 |
| Trading portfolio, gold ETF, crypto | 20,000 |
| Cash left uninvested in the long-term shares account (agreed point 24) | 2,000 |
| Gold bars, shop goods | 15,500 |
| Land and a car offered for sale | 48,000 |
| **Net zakatable wealth** | **114,840** |

114,840 × 2.5% = **2,871**. At the start of the year it was 108,940, above the nisab.

Not counted: term deposit, the 10,000 of long-term shares (their Zakat is on the company), retirement, bonds, life insurance, worn jewelry, money owed to her, rent deposit, undivided inheritance, home, rented flat, family car, Omar's account shared with her. One painting is left unanswered. With debts deducted in full, her 181,200 of debts are larger than her 114,840, so **nothing is due**.

## Omar: nothing due

He holds 15,000 today but held 2,500 when his year began, so a full year has not passed.

## Unpaid earlier years

Change Amina's **date you last paid** to 708 days (two lunar years) ago and save. The earlier year closes with 108,940 and owes **2,723.50**. That comes off the current year, which owes **2,802.91**, so the total is **5,526.41** (5,594.50 without the deduction). Set the date back to 354 days ago afterwards.

## Five-minute demo

| Time | Show | Say |
|---|---|---|
| 0:00–1:00 | Rules and sources | The questions sent to the team's consultant, what was chosen, where it differs from IIFA, what is not supported |
| 1:00–2:30 | Amina in Arabic: **2,871**, the sentence, "to make this accurate" | The answer first, then only what is missing. Classify the painting as trade goods: **2,891** |
| 2:30–3:00 | "How was this calculated?" and the account list; then set the last payment two lunar years back | Start of year, nisab, rate, and a reason on every account; unpaid years each calculated and totalled (**5,526.41**), then set the date back |
| 3:00–3:45 | Add a deposit of 10,000 to the current account dated 13 months ago, then reload | Nothing is stored: after the account syncs the start of year, the months and the amount (+250) change |
| 3:45–4:15 | Sign in as Omar | Not due: the year began below the nisab. He cannot change Amina's answers |
| 4:15–5:00 | Architecture | Computed from daily balances on each visit; assessment, classification, year and price are separate models; owner-only changes; gold price from Sure's own exchange rates, with an open dataset and Yahoo as fallbacks; tests |

The background worker must be running, or balances do not update after a change.
