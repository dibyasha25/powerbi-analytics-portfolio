-- 01_clean_and_rfm.sql
-- Run from pbi-01-online-retail: python scripts or DuckDB CLI.

CREATE OR REPLACE VIEW raw AS
SELECT * FROM read_csv_auto('data/processed/online_retail_raw.csv');

SELECT COUNT(*) AS raw_rows FROM raw;

-- Step 1: exact duplicates
CREATE OR REPLACE VIEW step1 AS
SELECT DISTINCT * FROM raw;

-- Step 2: bad-debt adjustments (invoice numbers starting with A)
CREATE OR REPLACE VIEW step2 AS
SELECT * FROM step1
WHERE InvoiceNo NOT LIKE 'A%';

-- Step 3: stock write-offs (negative qty, not a cancellation, GBP 0, no customer)
CREATE OR REPLACE VIEW step3 AS
SELECT * FROM step2
WHERE NOT (Quantity < 0
           AND InvoiceNo NOT LIKE 'C%'
           AND UnitPrice = 0
           AND CustomerID IS NULL);

CREATE OR REPLACE VIEW clean AS
SELECT
  InvoiceNo,
  UPPER(StockCode) AS StockCode,
  Description,
  Quantity,
  InvoiceDate,
  UnitPrice,
  CAST(CustomerID AS INTEGER) AS CustomerID,
  Country,
  Quantity * UnitPrice AS LineRevenue
FROM step3;

-- Check against Power BI Net Revenue card (expected 9,737,069.01)
SELECT ROUND(SUM(LineRevenue), 2) AS net_revenue FROM clean;

-- RFM base: one row per customer with at least one purchase line.
-- Recency  = days from the customer's last purchase to snapshot (day after last invoice date)
-- Frequency = distinct non-cancelled invoices
-- Monetary  = net revenue (cancellations netted off)
CREATE OR REPLACE VIEW rfm_base AS
SELECT
  CustomerID,
  DATE_DIFF('day',
            MAX(InvoiceDate) FILTER (WHERE Quantity > 0)::DATE,
            (SELECT MAX(InvoiceDate)::DATE + 1 FROM clean)) AS Recency,
  COUNT(DISTINCT InvoiceNo) FILTER (WHERE InvoiceNo NOT LIKE 'C%') AS Frequency,
  ROUND(SUM(LineRevenue), 2) AS Monetary
FROM clean
WHERE CustomerID IS NOT NULL
GROUP BY CustomerID
HAVING COUNT(*) FILTER (WHERE Quantity > 0) > 0;

-- RFM scores, 5 = best. Customers with Monetary <= 0 are excluded.
-- R and M: quintiles (NTILE). Recency sorts DESC so the most recent buyers land in 5.
--   CustomerID is a tie-breaker so ties split the same way on every run.
-- F: fixed bands, because a third of customers have exactly 1 invoice and NTILE
--   would give identical behaviour different scores.
CREATE OR REPLACE VIEW rfm_scored AS
WITH scores AS (
  SELECT
    CustomerID, Recency, Frequency, Monetary,
    NTILE(5) OVER (ORDER BY Recency DESC, CustomerID) AS R_score,
    CASE
      WHEN Frequency = 1 THEN 1
      WHEN Frequency = 2 THEN 2
      WHEN Frequency = 3 THEN 3
      WHEN Frequency BETWEEN 4 AND 5 THEN 4
      ELSE 5
    END AS F_score,
    NTILE(5) OVER (ORDER BY Monetary ASC, CustomerID) AS M_score
  FROM rfm_base
  WHERE Monetary > 0
)
SELECT *, CAST(R_score AS VARCHAR) || CAST(F_score AS VARCHAR) || CAST(M_score AS VARCHAR) AS RFM_code
FROM scores;

-- RFM segments. CASE takes the first match, so the order matters.
-- M is not used for naming; it feeds "revenue at risk" in Power BI.
CREATE OR REPLACE VIEW rfm_segments AS
SELECT
  *,
  CASE
    WHEN R_score >= 4 AND F_score >= 4 THEN 'Champions'
    WHEN R_score <= 2 AND F_score >= 3 THEN 'At risk'
    WHEN R_score >= 3 AND F_score >= 3 THEN 'Loyal'
    WHEN R_score >= 4 AND F_score <= 2 THEN 'New / Promising'
    WHEN R_score <= 2 AND F_score <= 2 THEN 'Hibernating'
    ELSE 'Needs attention'
  END AS Segment
FROM rfm_scored;

-- Export for Power BI (data/processed is gitignored)
COPY (SELECT CustomerID, Recency, Frequency, Monetary, R_score, F_score, M_score, RFM_code, Segment
      FROM rfm_segments) TO 'data/processed/rfm_segments.csv' (HEADER);
