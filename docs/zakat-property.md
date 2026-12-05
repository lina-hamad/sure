# Property Zakat classification (Shafi'i)

The Add/Edit Property form collects facts; `Zakat::PropertyClassifier` decides.
There is no manual "zakatable" toggle or percentage for property.

## Facts collected (Zakat section of Sure's property form)

1. **Basics**: property type, ownership %. Name and market value are Sure's own fields.
2. **Acquisition and purpose**: how acquired (purchased, inherited, gifted, other), date,
   original purpose (personal use, rental, trade/resale, business use, not sure),
   purchase price (only when purchased).
3. **Current details**: current use, monthly rent (only when rented out), annual expenses, mixed use.
4. **Change of intention**: no/yes; if yes, previous purpose, new purpose and date.

Facts that do not apply are cleared on save. The original purpose is never overwritten
by a change of intention; the change is stored beside it.

## Statuses

| Status | Value counted? | Report status |
| --- | --- | --- |
| `non_zakatable` | No | exempt |
| `non_zakatable_property` | No (rent counts as cash once held) | exempt |
| `trade_asset` | Yes, market value × ownership share | zakatable |
| `non_trade_property` | No | exempt |
| `requires_information` | No figure until answered | needs_info (pending) |
| `requires_fiqh_review` | No figure until a scholar decides | fiqh_review (pending) |

Unresolved statuses never produce a final figure; the report says "Not final".

## Cases

| # | Facts | Result |
| --- | --- | --- |
| 1 | Home, personal use | non_zakatable (residence) |
| 2 | Second home, personal use | non_zakatable (residence) |
| 3 | Bought for rent, rented out | non_zakatable_property; rent as cash |
| 4 | Rental, vacant between tenants | non_zakatable_property; rent as cash |
| 5 | Land, rented out | non_zakatable_property; rent as cash |
| 6 | Land for personal use | non_zakatable |
| 7 | Business premises in use | non_zakatable_property |
| 8 | Bought to resell, offered for sale | trade_asset |
| 9 | Land bought to resell, vacant | trade_asset |
| 10 | Bought to develop and sell | trade_asset |
| 11 | Inherited with intention to sell | non_trade_property (no purchase) |
| 12 | Inherited/gifted home offered for sale | non_trade_property |
| 13 | Bought to live in, later offered for sale | requires_fiqh_review |
| 14 | Intention changed | requires_fiqh_review (original purpose kept) |
| – | Mixed use | requires_fiqh_review |
| – | Bought to resell but lived in, no change reported | requires_fiqh_review (conflict) |
| – | Missing method, purpose, use, or purchase date | requires_information (fields named) |

## Not deducted

Expenses, maintenance and mortgage are not deducted from the property. Rent is never
added to the property value: it is counted as cash in the account it is paid into, so
it is not counted twice.

## Tests

`test/models/zakat/property_classifier_test.rb` (every case above, plus assessment
integration) and `test/controllers/zakat/asset_form_test.rb` (form renders the four
sections, has no toggle or percentage, and saves on edit).
