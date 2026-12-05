# Zakat demo family

`bin/rails demo_data:zakat` creates a family that walks through every zakat case, with 14 months of history so the hawl is checked on real balances. Running it again replaces the family. Code: `app/models/demo/zakat_generator.rb`; the numbers below are locked by `test/models/demo/zakat_generator_test.rb`.

- **Amina** (admin): `zakat@example.com`
- **Omar** (member): `zakat-member@example.com`
- Password: the one in `Demo::ZakatGenerator::PASSWORD`.
- Gold 130 USD/g, silver 1.6 USD/g, nisab basis average → **nisab 6,001 USD**. EUR → USD at 1.08.

## Amina's accounts

| Account | Case | Category | Balance | Counts | Rule |
|---|---|---|---:|---:|---|
| الحساب الجاري | Salary in, expenses out every month | Cash | 19,600 | 19,600 | R20, Q17 |
| نقد في البيت | Cash at home | Cash | 1,500 | 1,500 | R19 |
| توفير للزواج | Savings for a need | Cash | 5,000 | 5,000 | Q11 |
| حساب باليورو | Foreign currency, converted at the day's rate | Cash | 3,000 EUR = 3,240 | 3,240 | R20 |
| حساب عمر | Omar's account, shared read-only with Amina (no pencil) | Cash | 6,000 | 6,000 | — |
| حساب مشترك | Joint account, full control for Omar | Cash | 2,500 | 2,500 | Q16 |
| وديعة لأجل | Term deposit | Term deposit | 10,000 | 0 | Q4 |
| أسهم طويلة الأجل (لا أعرف…) | Long-term shares, company status unknown | Shares | 2,000 cash + 10,000 shares | 2,000 + 25% × 10,000 = **4,500** (estimate) | Q5, F1 |
| أسهم شركة تزكّي عني | Company pays zakat | Shares | 12,000 | 2,000 (cash only) | Q5 |
| صندوق نسبته الزكوية 30٪ | Zakatable share known from the fund's report | Shares | 12,000 | 2,000 + 30% × 10,000 = **5,000** | Q6, F1 |
| محفظة مضاربة | Shares held for trading | Trade goods | 12,000 | 12,000 | R23 |
| تقاعد 401k | Retirement | Retirement | 25,000 | 0 | Q8 |
| صندوق ذهب ETF | Gold fund | Gold and silver | 4,000 | 4,000 | Q12 |
| سندات شركات | Conventional bonds (+ dispose of interest) | Bonds | 6,000 | 0 | Q7 |
| تأمين على الحياة | Life insurance savings | Life insurance | 12,000 | 0 | Q13 |
| محفظة بيتكوين | Crypto | Crypto | 4,000 | 4,000 | Q9 |
| سبائك ذهب للادخار | Gold bars for savings | Gold and silver | 6,500 | 6,500 | R28 |
| حلي ذهب للبس | Worn jewelry (setting: not zakatable) | Jewelry | 3,000 | 0 | Q10 |
| بضاعة المحل | Shop inventory at market value | Trade goods | 9,000 | 9,000 | R39 |
| دين لي على صديق | Money owed to her | Money owed to you | 2,000 | 0 | Q3 |
| تأمين إيجار محجوز | Rent deposit held | Restricted | 1,200 | 0 | Q14 |
| حصة من إرث لم يُقسم | Undivided inheritance | Inheritance | 15,000 | 0 | Q15 |
| لوحة فنية | Not classified yet | Needs your answer | 800 | 0 | — |
| بيت السكن | Home | Personal use | 250,000 | 0 | R32 |
| شقة مؤجّرة | Rented flat | Rented property | 120,000 | 0 | R33 |
| أرض مدّخرة | Land kept, no intent to sell | Personal use | 30,000 | 0 | R35 |
| أرض معروضة للبيع | Land offered for sale | Trade goods | 40,000 | 40,000 | R34 |
| سيارة العائلة | Family car | Personal use | 15,000 | 0 | R37 |
| سيارة معروضة للبيع | Car offered for sale | Trade goods | 8,000 | 8,000 | R38 |
| قرض السكن | Mortgage | Debt | 180,000 | not deducted | Q2 |
| بطاقة ائتمان | Credit card | Debt | 1,200 | not deducted | Q2 |

**Result:** zakatable wealth **132,840**, above the nisab at the start of the year (116,640) and at the end → zakat **132,840 × 2.5% = 3,321 USD**.
Switch debts to "deduct in full": 181,200 of debts cover all 132,840 → zakat **0**.

## Omar

His own account (6,000, opened 200 days ago) and the joint account (2,500) make **8,500**, above the nisab. But at the start of his year he had only 2,500, so **a full year has not passed and no zakat is due yet** (Q18).

## Live demo script (5 minutes)

1. Sign in as Amina in Arabic: the zakat page shows **3,321** and "due".
2. Open **How we worked it out**: the six steps from 647,340 of wealth to 3,321.
3. Open **Your accounts**: what counts and what does not, with the reason. Show the estimate on the shares.
4. Pencil on **لوحة فنية** → category "Trade goods" → zakat goes up by 800 × 2.5% = 20.
5. **Settings** → debts "deduct in full" → zakat 0. Switch back.
6. **Backdated record:** add a 10,000 deposit to الحساب الجاري dated 13 months ago → after the sync the start-of-year and the month-by-month figures change, and zakat rises by 250.
7. Sign in as Omar: "not due yet, a full year has not passed".
