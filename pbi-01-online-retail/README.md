# PBI-01: Online Retail Customer Segmentation (RFM)

**Business question:** Which customers are worth keeping, and which valuable
customers are slipping away?
**Stakeholder:** a CRM / marketing manager deciding where to spend retention budget.

## Key findings
- **Champions are 24% of scored customers but 67% of scored revenue**
  (£5.55M of £8.29M).
- **399 "At risk" customers hold £588K (7.1%) of historical spend.** They placed
  4.3 orders on average and have been quiet for about 135 days: the best
  win-back target.
- **15.6% of invoices are cancellations** (about £894K of value).
- **Ranking products by gross revenue is misleading.** Two giant orders that were
  later cancelled ranked in the top 10 (e.g. Paper Craft, Little Birdie, £168K)
  but net to almost nothing, so the dashboard ranks by net revenue.

## Dashboard
![Overview](docs/screenshots/overview_v2.png)
![Segments](docs/screenshots/segments.png)

[Full report (PDF)](docs/online_retail_dashboard.pdf)

## Data
UCI Online Retail dataset (Chen, 2015): 541,909 invoice lines, 1 Dec 2010 to
9 Dec 2011, a UK online gift retailer with many wholesale customers.
**Grain:** one row per invoice line.
**Licence and citation:** [Creative Commons Attribution 4.0 International (CC BY 4.0)](https://creativecommons.org/licenses/by/4.0/legalcode).
Chen, D. (2015). Online Retail [Dataset]. UCI Machine Learning Repository.
https://doi.org/10.24432/C5BW33

## Approach
1. **Clean** in Power Query and again in DuckDB SQL; the row counts match at every step
   (541,909 → 536,641 → 536,638 → 535,302). Rules are in `docs/cleaning-log.md`.
2. **Model** a star schema in Power BI: `fact_sales`, `dim_customer`, `dim_product`, `dim_date`.
3. **Score** customers with RFM in SQL (`sql/01_clean_and_rfm.sql`): Recency and
   Monetary with `NTILE(5)`, Frequency in value bands, because one-time buyers are 34%
   of customers and `NTILE` would split identical customers.
4. **Segment** into Champions, Loyal, At risk, New / Promising, Needs attention, Hibernating.
5. **Report** in two pages with a "So what?" box on each.

## Data traps I found
- 5,268 exact duplicate lines; 3 bad-debt adjustment rows; 1,336 stock write-offs.
- 9,251 cancellation lines (invoice numbers starting with C) and 2,937 non-product
  lines (postage, fees, manual entries).
- 25% of lines have no customer ID (guest checkouts, £1.46M of revenue); they cannot be segmented.
- December 2011 covers only 1 to 9 December, so it looks like a collapse but is not.
- Zero-price lines carry stock notes (check, mailout, website fixed) as descriptions.
- Gross revenue rankings are inflated by orders that were cancelled later.
- 8 customers appear under more than one country.

## Reconciliation
Scored revenue £8,291,748.56 = Net Revenue £9,737,069.01 minus guest lines
£1,458,549.59 (and the effect of 55 unscored customers). Every number on the
dashboard is reproducible from the SQL file.

## How to run
1. Download the raw file from UCI into `data/raw/` (not committed).
2. `python scripts/q.py "SELECT COUNT(*) FROM clean"` rebuilds the cleaning and RFM views.
3. Open `powerbi/online_retail_rfm.pbix` in Power BI Desktop.

## What I learned
Cancellations have to be netted, not dropped: the two largest orders in the data never
happened, and ranking by gross revenue would have put them at the top. With a third of
customers on exactly one invoice, `NTILE` gave identical customers different Frequency
scores, so I switched to fixed bands. Zero-price stock notes overwrote real product names,
and I fixed it by ignoring those lines when choosing a name. Building the cleaning in both
Power Query and SQL, and matching row counts at every step, caught mistakes that one tool
alone would have hidden.
