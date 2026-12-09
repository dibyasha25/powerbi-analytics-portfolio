# PBI-01 Cleaning Log

Source: UCI Online Retail (Chen, 2015) — 541,909 rows, 1 Dec 2010 – 9 Dec 2011.
Grain: one row per invoice line (invoice × product).
Tool: Power Query in Power BI; each step below is a named applied step.

| # | Step | Rows after | Why |
|---|------|-----------|-----|
| 1 | Set types | 541,909 | InvoiceNo/StockCode as text so cancellation codes like C536379 don't error |
| 2 | Remove exact duplicates | 536,641 (−5,268) | Identical rows double-count revenue |
| 3 | Remove bad-debt adjustments | 536,638 (−3) | 'A' invoices are accounting entries, not sales |
| 4 | Remove stock write-offs | 535,302 (−1,336) | Negative qty, not cancellations, £0, no customer: inventory adjustments |
| 5 | Uppercase StockCode | 535,302 | 112 codes differ only by case; Power BI relationships are case-insensitive |
| 6 | Add IsCancellation | 9,251 TRUE | Kept, not deleted, so revenue can be netted |
| 7 | Add IsNonProduct | 2,937 TRUE | Postage, fees, manual adjustments: excluded from product analysis only |
| 8 | Add HasCustomer | 133,698 FALSE | Guests count in sales, excluded from customer segmentation |
| 9 | Add LineRevenue | 535,302 | Quantity × UnitPrice; negative for cancellations |

## Other notes
- 1,174 rows have UnitPrice 0 with positive quantity — kept (add £0); likely free items/samples.
- DCGS… stock codes are real products, so not flagged as non-product.
- December 2011 has only 8 trading days (1–9 Dec): partial month.
- Biggest finding: the two largest orders never happened. Customer 12346's 74,215 jars (£77,183.60) were cancelled 16 minutes later (C541433); customer 16446's 80,995 items (£168,469.60) 12 minutes later (C581484).

## Exact rules (as implemented in sql/01_clean_and_rfm.sql)
1. **Duplicates:** drop rows identical across all 8 columns, keeping one copy (`SELECT DISTINCT *`). 541,909 -> 536,641.
2. **Bad-debt:** drop rows where `InvoiceNo LIKE 'A%'` (accounting adjustments, e.g. A563185). 536,641 -> 536,638.
3. **Write-offs:** drop rows where ALL of these hold: `Quantity < 0`, `InvoiceNo NOT LIKE 'C%'` (not a cancellation), `UnitPrice = 0`, `CustomerID IS NULL`. 536,638 -> 535,302.
