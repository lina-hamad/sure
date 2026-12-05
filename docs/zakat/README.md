# Zakat in Sure

Sure works out the zakat a person expects to pay from their own records, and shows **every step and every rule** it used.
The number is never a black box: each account becomes a line with its category, the ruling applied, its source, and the amount that counts.

- Page: **Zakat** in the sidebar (`/zakat`).
- Code: `app/models/zakat/` (calculator), `app/controllers/zakat_controller.rb`, `app/controllers/zakat/`.
- Rulings: approved by the project's sheikh (decisions in [rules.md](rules.md)), based on the International Zakat Organization (IZO) decisions, with the sources listed there.
- Demo family with every case, and a 5-minute demo script: [demo.md](demo.md).

## The page

The page leads with the answer and keeps the details one click away:

- **The answer:** the zakat due on your zakat date, a status line (due · below the nisab · a full year has not passed) and three figures: zakatable wealth, nisab, rate.
- **How we worked it out** (closed card): the six steps below, one line each, with your numbers and the final formula.
- **Your accounts** (closed card): what counts and what does not, each account with its category and amount; the ruling shows on hover and in the pencil window, where you can change the category.
- **Month by month** (closed card, loaded only when opened).
- **Reminders** (closed card): rulings that need your attention, such as disposing of interest from bonds.
- **Settings** (button, opens a window): metal prices, nisab basis, debts, jewelry, year type and zakat date.

## The process, step by step

| # | Step | What Sure does |
|---|------|----------------|
| 1 | **Your wealth** | Takes every active account that counts in your finances (owned by you, or shared with you and included in your finances), with its balance **on the zakat date**, converted to your family currency at that day's rate. Each account gets a zakat category from its type, or the one you chose. |
| 2 | **What counts** | Adds up only what is zakatable. Excluded accounts stay visible with the reason. |
| 3 | **Debts** | By your setting: **not deducted** (default, IZO) or **deducted in full**. |
| 4 | **Nisab** | Gold 85 g, silver 595 g, or the average of both (default), at the price per gram you entered. |
| 5 | **Hawl (one lunar year)** | Zakat is due only if your wealth reached the nisab **at the start and at the end** of the year (Hanafi view, approved by the sheikh). Dips during the year do not break the hawl. |
| 6 | **Zakat** | Base × 2.5% (hijri year) or 2.577% (gregorian year). |

The **month by month** card shows, for each of the last 12 months, the base and the zakat it would make if the year ended then.

## Always up to date

Sure never stores the zakat result. Every visit computes it from Sure's **daily balances**, which Sure rebuilds whenever a record is added, edited, deleted or imported, **including backdated records**. So a backdated transaction changes the balance on the zakat date, the hawl check, and the monthly breakdown on the next page load after the account syncs.

## Settings (per person)

Zakat is a personal duty, so each member has their own settings (`zakat_profiles`).

| Setting | Options | Default | Why |
|---|---|---|---|
| Nisab basis | gold · silver · average | **average** | Gold suits rich countries, silver suits poor ones (sheikh, Q1). The average is the middle ground. |
| Debts | not deducted · deducted in full | **not deducted** | IZO; the sheikh asked for both options (Q2). |
| Jewelry worn by a woman | not zakatable · zakatable | **not zakatable** | Q10, the user chooses. |
| Year | hijri (2.5%) · gregorian (2.577%) | **hijri** | Rule 42. |
| Zakat date | any date | today | The day your hawl ends. |
| Gold and silver price per gram | in your currency | required | Used for the nisab. |

## Per-account answers

Some rulings depend on facts only the user knows. Sure asks them on the account's zakat line (`zakat_account_settings`), and anyone who can edit the account can answer:

- **Category** — change the default category (e.g. land offered for sale → trade goods).
- **Shares and funds held long term** — "Does the company or fund pay zakat for you?" yes / no / don't know. The cash in the account always counts. If the company pays, the holdings count for nothing. If no or unknown, the share of the company's zakatable assets is due: enter it as a percent from the company's report, or Sure estimates it at **25% of market value** and says so.
- **Gold jewelry** — category "Jewelry worn" (follows your setting) or "Gold and silver" (kept as savings, always counts).

Only people who can edit an account (its owner, or a member it is shared with in full control) see the pencil and can change these answers.

## Trade goods are valued at market value

Trade goods, crypto, gold, silver and shares held for trading count at their **market value on the zakat date**, never at book value or purchase cost (IZO; sheikh). In Sure this is the account's balance on that date, which is its market value (holdings are priced from market data; valuations are what the user entered as today's value).

## Assumptions and limits

- **Prices of gold and silver** are entered by the user; the same prices are used for the hawl start and end checks.
- **Balances before an account's first record** count as zero, so the hawl can only be checked from the first record onwards.
- **Joint accounts (khultah):** shared accounts count fully for each member who includes them in their finances; splitting by ownership share is not in this version.
- **Undivided inheritance, restricted deposits and receivables** are excluded only when the user picks that category for the account.
- **Interest income** is not zakat; Sure only shows a reminder to dispose of it for conventional bonds.
- Missing exchange rates: the account is left out with a warning.
- This is a planning tool. For a binding answer, ask a qualified scholar.
- **F1–F4** (shares when the company does not pay, inheritance, joint accounts, restricted deposits) are our proposals from the sources, pending the sheikh's final confirmation.

## Arabic

The whole app, sign-in and onboarding included, is translated into Arabic and laid out right to left. The language picked on the sign-in page stays on every page and is saved to the account.

## Tests

| File | What it checks |
|---|---|
| `test/models/zakat/assessment_test.rb` | The rules: nisab bases, hawl start and end (including a dip during the year), debts both ways, shares (company pays, estimate, known percent), trade goods, jewelry setting, currencies, permissions, a **backdated record** changing the result, the monthly breakdown. |
| `test/controllers/zakat_controller_test.rb` | The page in English and Arabic with no missing text, settings, per-account answers and who may change them. |
| `test/models/demo/zakat_generator_test.rb` | The demo family: every category covered, Amina owes 3,321, Omar's hawl not complete. |
| `test/controllers/concerns/localize_test.rb` | Arabic right to left, and the picked language kept across pages and sign-in. |
