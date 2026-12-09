# Sprint 4 — BigQuery Optimization, Automation & Visualization

Tools: BigQuery (GCP), Looker Studio. Deliverables: PDF documentation + SQL scripts.

## N1 — Cost Optimization (mandatory level)
- Ex1: Dry Run + JOIN + DATE() — byte estimation before execution (full table scan: 5.15 MB)
- Ex2: Partitioned & clustered table (PARTITION BY DATE, CLUSTER BY business_id) with regenerated dates
- Ex3: Cost benchmark — silver vs gold tables (5.15 MB vs 3.15 MB)
- Ex4: Materialized view mv_daily_sales (smart caching, CREATE OR REPLACE)

## N2 — Analytical SQL
- Ex1: CTE + HAVING — VIP customer profile with WHERE declined = 0
- Ex2: Window functions — LAG + SAFE_DIVIDE (day-over-day variation)
- Ex3: YTD running totals — SUM OVER with PARTITION BY
- Ex4: ROW_NUMBER + QUALIFY — third purchase per user

## N3 — Automation & Visualization
- Ex1: dim_transactions_flat (CTAS + CROSS JOIN UNNEST + JOIN, data flattening)
- Ex2: Top 5 best-selling products
- Ex3: Pipeline — UDF calculate_tax (21% VAT, centralized), CTAS to gold,
  scheduled query (daily, 06:00 UTC) and Looker Studio dashboard:
  "Sales Performance Monitor" (KPI scorecards, monthly revenue evolution, Top 10 products table)

## Deliverables
- `S4_N3_Ex3_Yuliana_VASSILEVA_Data_Studio.pdf` - Data Studio dashboard
- `Sprint4_Yuliana_VASSILEVA.sql` — all exercises with numbered headers (N1/N2/N3)
- `Sprint4_Yuliana_VASSILEVA.pdf` — exercise-by-exercise documentation, incl. Data Studio dasboard
