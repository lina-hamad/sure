# Zakat and Arabic: architecture, decisions and security

How the Zakat feature and the Arabic (right-to-left) version are built, why each choice was made, and how they are protected and tested. The rules themselves and their sources are in [zakat.md](zakat.md); the demo in [zakat-demo.md](zakat-demo.md).

## 1. Goals that shaped the design

| Goal (from the brief) | What it forced |
|---|---|
| Show expected Zakat and explain every amount and rule | Every account becomes a *line* with a category, a status and a reason. Nothing is a black box. |
| Update when records are added, edited, deleted or imported, backdated ones included | **Nothing is stored.** Every page reads Sure's daily balances. |
| Keep existing features and permissions | New tables only; no column added to Sure's tables. Reuse Sure's balances, exchange rates, charts, design system and permissions. |
| Monthly breakdown (nice to have) | The same per-date calculation run on month ends. |
| Arabic users | A full right-to-left layout, not only translated strings. |

## 2. Components

```mermaid
flowchart TD
  U[Browser] -->|GET /zakat| ZC[ZakatController#show]
  U -->|lazy turbo-frame| ZT[ZakatController#timeline]
  U -->|PATCH| PC[Zakat::ProfilesController]
  U -->|PATCH| CC[Zakat::ClassificationsController]
  ZC --> R[Zakat::Report]
  ZT --> R
  R --> H[Zakat::Hawl<br/>which year, which dates]
  R --> A[Zakat::Assessment<br/>one date: lines and totals]
  R --> T[Zakat::Timeline<br/>the hawl line]
  R --> MP[Zakat::MetalPrice<br/>price of a gram]
  A --> B[(balances<br/>Sure's daily table)]
  A --> C[(zakat_classifications)]
  A --> X[Money#exchange_to<br/>Sure's exchange rates]
  R --> P[(zakat_profiles)]
  MP --> X
  MP --> CA[Zakat::CurrencyApi<br/>fallback]
  MP --> Y[Yahoo Finance<br/>fallback]
```

| Part | Responsibility | File |
|---|---|---|
| `Zakat` | Constants: rates, year length, nisab grams | `app/models/zakat.rb` |
| `Zakat::Profile` | One per user: dates, nisab metal, calendar, debts and jewelry choices | `app/models/zakat/profile.rb` |
| `Zakat::Classification` | The user's answer for one account; the defaults by account type | `app/models/zakat/classification.rb` |
| `Zakat::Hawl` | Value object: which year is assessed, its start and end, missed years | `app/models/zakat/hawl.rb` |
| `Zakat::Assessment` | Pure calculation for **one date**: a line per account, totals, notices | `app/models/zakat/assessment.rb` |
| `Zakat::Report` | Everything the page shows: latest year, start-of-year check, earlier years, months | `app/models/zakat/report.rb` |
| `Zakat::Timeline` | The hawl line: the report's net wealth every 14 days against the nisab | `app/models/zakat/timeline.rb` |
| `Zakat::MetalPrice` | Price of a gram of gold or silver, with its source and date | `app/models/zakat/metal_price.rb` |
| `Zakat::CurrencyApi` | Fallback price from an open dataset | `app/models/zakat/currency_api.rb` |
| `Demo::ZakatGenerator` | A demo family covering every case | `app/models/demo/zakat_generator.rb` |
| Arabic | `ar` locale files, `LanguagesHelper#text_direction`, logical Tailwind classes, `Localize` concern | `config/locales/**/ar.yml`, `app/helpers/languages_helper.rb`, `app/controllers/concerns/localize.rb` |

Conventions followed from `AGENTS.md`: plain Ruby objects in `app/models` (no services folder), `Current.user` and `Current.family`, Minitest with fixtures, the `DS::` design system components, every string through `t()`.

## 3. How one page is calculated

1. `Hawl.for(anchor)` takes the later of *last paid* and *reached the nisab* and works out the year being assessed (`start_on`, `assess_on`) and the number of earlier unpaid years.
2. `Assessment.new(date: assess_on)` reads, in **one query**, the latest balance of each owned account on or before that date (`DISTINCT ON (account_id, currency)` on `balances`).
3. Each account gets a category (the user's classification, else the default by type), then a status and the amount that counts: `zakatable`, `exempt`, `debt_deducted`, `debt_ignored`, `needs_info`, `no_history`, `missing_rate`, `not_supported`.
4. Amounts are converted with `Money#exchange_to(family_currency, date:)`, the rate **of that date**.
5. `MetalPrice.quote(date:)` gives the gram price; the nisab is 85 g × gold or 595 g × silver.
6. `Report` checks the start of the year with a second `Assessment` (Q18: only the first and last day count), deducts earlier unpaid Zakat only if the user deducts debts, and multiplies by 2.5% (hijri) or 2.577% (gregorian).
7. Earlier years and months reuse the same `Assessment` through a per-date cache, so the rules live in one place.

## 4. Design decisions

| # | Decision | Alternatives | Why |
|---|---|---|---|
| D1 | **Compute on read; store nothing** | Store results and refresh on change | Sure already rebuilds daily balances after any add, edit, delete or import, backdated included. Reading them is always correct and needs no invalidation logic. |
| D2 | **A line per account with status and reason** | A single total | The brief asks to explain each amount; unknown is never shown as zero (`no_history`, `missing_rate`, `needs_info`). |
| D3 | **Only accounts the user owns** | All family accounts, or all shared ones | Zakat is a personal duty. Counting a shared account would make two people pay for the same money. |
| D4 | **Defaults by account type, asked otherwise** | Guess every account | Sure's type often settles it (checking is cash, a 401k is retirement); a property or a brokerage account cannot be guessed, so the page asks. |
| D5 | **Classifications in their own table, keyed by user and account** | Columns on `accounts` | Leaves Sure's tables untouched (upgrade-safe) and keeps each person's answers separate. |
| D6 | **Settings per user (`zakat_profiles`)** | Per family | Choices like the nisab metal and debts are personal. |
| D7 | **Hawl: first and last day only** | Break the year at any dip | The consultant's ruling (Q18, Hanafi). The hawl line shows dips for information only. |
| D8 | **Debts: none, or all in full** | Only the part due now | The consultant asked for exactly these two options. |
| D9 | **Long-term shares exempt, their uninvested cash counted** | Exempt the whole account | Consultant's Q5 for the shares; agreed point 24 for the cash. |
| D10 | **Metal price from Sure's exchange rates first** (XAU/XAG) | A separate price feed only | The same rates every account is converted with, straight in the family currency, stored for past dates. The open dataset and Yahoo stay as fallbacks for providers that do not cover metals. |
| D11 | **Users cannot type a metal price** | Allow an own price | A typed price would let a user move their own nisab. Only the demo pins one, so its figures stay stable. |
| D12 | **Earlier years: each on its own dates, at most 10** | One total | Each year has its own balances and its own gold price; the cap bounds the work per page. |
| D13 | **The hawl line reuses `multi-series-chart`** | A new chart library | No new JavaScript; it looks and behaves like Sure's Reports charts. |
| D14 | **Lazy turbo-frame for the hawl line** | Render with the page | About 27 extra balance queries; the headline figure does not wait for them. |
| D15 | **Arabic with logical classes** (`ms-`, `pe-`, `text-start`, `border-s`) and `dir` on `<html>` | Separate RTL stylesheet | One layout serves both directions; arrow icons are mirrored by a single helper. |
| D16 | **Language picked on the sign-in page, remembered** | Only in settings | The first choice a user makes; kept in a cookie, saved to the account at sign-in, and on every page after. |

## 5. Performance

- One balance query per date assessed; the per-date cache in `Report` means a date is never read twice in a request.
- Page load: the latest year and its start (2 queries) plus 12 month ends plus earlier years (at most 10 × 2). The hawl line (about 27 dates) loads separately when scrolled into view.
- Metal prices: stored by Sure as exchange rates; fallback prices cached 12 hours, the last one kept 7 days.
- Accounts are loaded once with their accountables preloaded (no N+1).

## 6. Security

| Area | How it is protected | Checked by |
|---|---|---|
| Authentication | Every Zakat route goes through `ApplicationController` authentication | Controller tests sign in |
| Authorization | Accounts are found through `Current.user.owned_accounts` scoped to `Current.family`; any other id is **not found** (404), so existence is not leaked | `does not let a user classify an account they do not own` |
| Data isolation | Assessments read only the user's owned accounts; profiles and classifications belong to the user | `ignores accounts the user does not own, even when shared with them` |
| Mass assignment | Strong parameters: profile (dates, metal, calendar, two choices), classification (category only) | `ignores a metal price typed by the user`, `takes no amount per debt` |
| Validation | Category must fit the account type; dates not in the future; metal and calendar from fixed lists; DB check constraints | `classification_test`, `rejects an unknown nisab metal` |
| CSRF | Rails authenticity token on every form; changes use PATCH | Rails default |
| XSS | All output through ERB escaping and `t()`; no `html_safe` or `raw` in Zakat views; chart data in an escaped attribute and its tooltip escapes labels | Brakeman |
| Open redirect | After a language change, `redirect_to` only accepts fixed names (`"zakat"`, `"home"`…) | `users_controller` case statement |
| Locale input | `locale` param and cookie are used only if they are an available locale | `ignores a language that is not supported in the cookie`, `ignores invalid locale param` |
| Outgoing requests | Fixed hosts only (no user input in URLs, so no SSRF); 4-second timeouts; only a date and a metal are sent | `currency_api_test` |
| Privacy | Amounts and the chart use Sure's `privacy-sensitive` class | — |
| Demo accounts | Published password, so the generator refuses to run in production | `Demo::ZakatGenerator#generate!` |
| Static scan | **Brakeman 7.1.2: 0 security warnings** (203 controllers, 865 templates) | `bin/brakeman` |

Known and accepted:

- `?locale=` in a link changes the signed-in user's saved language on a GET. Low impact (display only), and matches how Sure already switched language.
- Metal and exchange rates come from third parties (the instance's provider, an open dataset, Yahoo). The page shows the price, its date and its source.
- An authenticated user can make the server do a few dozen balance queries per page view; bounded by the 10-year and 14-day limits.

## 7. Tests

| File | Covers |
|---|---|
| `test/models/zakat/assessment_test.rb` | Every category, debts both ways, long-term cash, jewelry, currencies, unknown balances, ownership |
| `test/models/zakat/hawl_test.rb` | Which year is assessed, hijri and gregorian, missed years |
| `test/models/zakat/report_test.rb` | Start-and-end rule, rates |
| `test/models/zakat/past_years_test.rb` | Earlier years, both opinions on deducting them, unknown years, the 10-year cap |
| `test/models/zakat/timeline_test.rb` | The hawl line: dates, agreement with the headline, dips, start below the nisab, chart data |
| `test/models/zakat/records_update_test.rb` | Adding, editing, deleting and importing backdated records changes the result |
| `test/models/zakat/metal_price_test.rb` | Sure's rates first, weekend fallback, provider errors, open dataset, Yahoo, cached price |
| `test/models/zakat/currency_api_test.rb`, `classification_test.rb` | Fallback price source; categories and defaults |
| `test/controllers/zakat_controller_test.rb` | Pages, Arabic with no missing text, settings, permissions, hawl line endpoint |
| `test/controllers/concerns/localize_test.rb`, `test/helpers/*` | Right to left, language picker, kept across pages and sign-in, mirrored icons |
| `test/models/demo/zakat_generator_test.rb` | The demo's figures |

## 8. Limits

See *Not supported* and *Open questions* in [zakat.md](zakat.md). In short: no Zakat on crops, livestock or companies; no payment recording; no splitting of joint accounts by share; transaction screens are not yet translated into Arabic.
