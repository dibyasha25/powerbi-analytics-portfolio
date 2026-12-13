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
- Zero-price lines carry stock notes (check, mailout, website fixed) as Description. dim_product ignores them when picking a product name.
- Biggest finding: the two largest orders never happened. Customer 12346's 74,215 jars (£77,183.60) were cancelled 16 minutes later (C541433); customer 16446's 80,995 items (£168,469.60) 12 minutes later (C581484).

## Exact rules (as implemented in sql/01_clean_and_rfm.sql)
1. **Duplicates:** drop rows identical across all 8 columns, keeping one copy (`SELECT DISTINCT *`). 541,909 -> 536,641.
2. **Bad-debt:** drop rows where `InvoiceNo LIKE 'A%'` (accounting adjustments, e.g. A563185). 536,641 -> 536,638.
3. **Write-offs:** drop rows where ALL of these hold: `Quantity < 0`, `InvoiceNo NOT LIKE 'C%'` (not a cancellation), `UnitPrice = 0`, `CustomerID IS NULL`. 536,638 -> 535,302.

## RFM decisions (sql/01_clean_and_rfm.sql, view `rfm_base`)
- **Purchase line:** `Quantity > 0` and `InvoiceNo NOT LIKE 'C%'`. Non-product codes (postage, fees, manual lines) are included as purchases. Reason: they are real charges to the customer and are already in Net Revenue (9,737,069.01), so the RFM data stays reconciled with the dashboard. Side effect: a customer who only ever bought POST still counts as a customer.
- **Customers:** 4,339 customers with an ID and at least one purchase line (4,372 have an ID; 33 only have cancellations).
- **Snapshot date:** 2011-12-10, the day after the last invoice (9 Dec 2011). Recency ranges 1 to 374 days.
- **Frequency:** distinct non-cancelled invoices. **Monetary:** net revenue, cancellations netted off, rounded to 2 decimals.
- **Excluded from scoring:** the 22 customers with Monetary <= 0. They returned as much as they bought, so they can't be ranked as buyers. This leaves **4,317 scored customers**.

## RFM scoring (view `rfm_scored`)
- **Scored customers:** 4,317 (Monetary > 0 only).
- **F_score uses fixed bands, not NTILE:** 1 invoice = 1, 2 = 2, 3 = 3, 4-5 = 4, 6+ = 5. Band sizes: 1,475 / 832 / 508 / 630 / 872. Reason: 1,475 customers (34%) have exactly 1 invoice, so NTILE would split identical behaviour across two scores by CustomerID order. Bands give the same score to the same behaviour. No band is tiny (smallest is 508); score 1 is large because one-time buyers are a real third of the base, so the cut points were kept.
- **R_score and M_score use NTILE(5):** Recency sorts DESC so fewer days = 5; Monetary sorts ASC so more revenue = 5. Customers on a boundary day are split by CustomerID order; the effect is under one day of recency.

## RFM segments (view `rfm_segments`)
CASE order, first match wins: Champions (R>=4, F>=4); At risk (R<=2, F>=3); Loyal (R>=3, F>=3); New / Promising (R>=4, F<=2); Hibernating (R<=2, F<=2); Needs attention (everything else). M is not used for naming; it is the revenue-at-risk measure.

| Segment | Customers | Revenue (GBP) |
|---|---|---|
| Champions | 1,017 | 5,553,055.35 |
| Loyal | 594 | 1,073,306.43 |
| Hibernating | 1,329 | 590,898.01 |
| At risk | 399 | 587,836.62 |
| New / Promising | 506 | 247,207.92 |
| Needs attention | 472 | 239,444.23 |

- Checks: segments sum to 4,317 customers and GBP 8,291,748.56, equal to rfm_base with Monetary > 0.
- **Champions:** 1,017 customers (23.6%) hold GBP 5,553,055.35, 67.0% of scored revenue.
- **Headline:** 399 At risk customers (avg 4.3 invoices, ~135 days since last purchase) hold GBP 587,836.62, about 7.1% of scored revenue. Wording: this is historical spend by customers who have gone quiet, not a forecast of lost future revenue.
- Reconciliation to Net Revenue (9,737,069.01): guest lines without CustomerID +1,458,549.59; 22 excluded customers -2,817.90; 33 cancellation-only customers -10,411.24. These three sum to the 1,445,320.45 gap (proved by query: guest revenue 1,458,549.59 comes from `SUM(LineRevenue) WHERE CustomerID IS NULL`). Guest revenue plus the 22 excluded customers alone is 1,455,731.69, so the 33 cancellation-only customers are needed to close the chain.
