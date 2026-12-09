# PBI-01 · Online Retail: Who Are Our Best Customers, and Who Are We Losing?

> **Status:** work in progress (Dec 2026). Data cleaning ✅ · Data model ⏳ · Dashboard ⏳ · Customer segmentation (RFM) ⏳

A Power BI project on one year of real transactions from a UK online gift retailer. The goal is a dashboard a CRM / marketing manager can use to decide **where to spend retention budget**.

## Business questions

1. Who are the most valuable customers, and how concentrated is revenue among them?
2. Which valuable customers are slipping away, and how much revenue is at stake?
3. Which customer segment should get which action: reward, win back, nurture, or ignore?

## Key findings

**Finding 1: the two biggest orders in the dataset never happened.**
Customer 12346's single order of 74,215 storage jars (£77,183.60) was cancelled 16 minutes later (invoice C541433). Customer 16446's order of 80,995 paper-craft items (£168,469.60) was cancelled 12 minutes later (C581484). Any analysis that drops cancellations instead of netting them counts £245k of revenue that never existed and ranks two zero-value customers among the "most valuable".

*(Findings on segments, revenue concentration and at-risk customers will be added as the dashboard is built.)*

## Dashboard

*(Screenshots will go here: Overview · Customer segments · At-risk customers.)*

## Data

- **Source:** [UCI Machine Learning Repository: Online Retail](https://archive.ics.uci.edu/dataset/352/online+retail) (Chen, 2015).
- **Licence:** [Creative Commons Attribution 4.0 International (CC BY 4.0)](https://creativecommons.org/licenses/by/4.0/legalcode).
- **Citation:** Chen, D. (2015). Online Retail [Dataset]. UCI Machine Learning Repository. https://doi.org/10.24432/C5BW33
- **Coverage:** 1 Dec 2010 – 9 Dec 2011, 541,909 invoice lines, 8 columns.
- **Grain:** one row per invoice line (invoice × product).
- **Not in this repo:** the raw `.xlsx` (download it from UCI into `data/raw/`).

## Data traps found during cleaning

| Trap | Size | What I did |
| --- | --- | --- |
| Exact duplicate rows | 5,268 rows | Removed |
| Cancellations ('C' invoices, negative quantity) | 9,251 rows | **Kept and flagged**, so revenue can be netted |
| Bad-debt accounting adjustments ('A' invoices) | 3 rows | Removed: not sales |
| Stock write-offs (negative qty, not cancellations, £0, no customer) | 1,336 rows | Removed: inventory adjustments, not sales |
| Product codes that differ only by upper/lower case | 112 codes | Uppercased: Power BI relationships ignore case |
| Non-product codes (postage, fees, manual adjustments, vouchers) | 2,937 rows | Flagged; excluded from product analysis only |
| Guest checkouts (no CustomerID) | 133,698 rows (15% of net revenue) | Kept in sales totals; excluded from customer segmentation |
| December 2011 has only 8 trading days | 1 month | Marked as a partial month in trends |

Full step-by-step log with row counts: [`docs/cleaning-log.md`](docs/cleaning-log.md).

**Result:** 535,302 clean rows · gross sales £10,631,048.74 · cancellations −£893,979.73 · **net revenue £9,737,069.01**.

## Approach

1. **Clean** in Power Query: 9 named steps, each one a line in the cleaning log.
2. **Model** as a star schema: `fact_sales` + `dim_customer`, `dim_product`, `dim_date`, with all measures in a `_Measures` table.
3. **Segment** customers with RFM (Recency, Frequency, Monetary) scored into quintiles with SQL `NTILE(5)` in DuckDB, cross-checked against the Power BI totals.
4. **Dashboard:** Overview, Customer segments, At-risk customers.

## Repo layout

```
pbi-01-online-retail/
├── data/raw/            # Online_Retail.xlsx (not committed)
├── docs/
│   ├── cleaning-log.md
│   └── screenshots/
├── powerbi/online_retail_rfm.pbix
└── README.md
```

## How to run

1. Download `Online Retail.xlsx` from the UCI link above and save it as `data/raw/Online_Retail.xlsx`.
2. Open `powerbi/online_retail_rfm.pbix` in an up-to-date Power BI Desktop.
3. If Power BI can't find the file, go to **Transform data → Data source settings** and point it at your copy, then **Refresh**.

## What I learned

*(To write at the end, in my own words.)*
