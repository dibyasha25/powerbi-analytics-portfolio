-- 01_clean_and_rfm.sql
-- Run from pbi-01-online-retail: python scripts or DuckDB CLI.

CREATE OR REPLACE VIEW raw AS
SELECT * FROM read_csv_auto('data/processed/online_retail_raw.csv');

SELECT COUNT(*) AS raw_rows FROM raw;
