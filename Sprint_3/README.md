# Sprint 3 – Data Analytics Specialization (BigQuery)

## Overview
End-to-end analytics project on Google BigQuery following the **Medallion Architecture** (Bronze → Silver → Gold), using public data loaded from Google Cloud Storage.

## What I did
- **Bronze**: created external tables pointing to CSVs in Cloud Storage (batch loading with schema auto-detection).
- **Silver**: data cleaning & materialization with `CREATE OR REPLACE TABLE ... AS SELECT` — column renaming, `SAFE_CAST`, `IFNULL`, `UNNEST(SPLIT())` to convert comma-separated product IDs into `ARRAY<INT64>`, and `UNION ALL` to merge regional user tables.
- **Gold**: analytics layer — `CREATE OR REPLACE VIEW` with JOIN + AVG + `CASE WHEN` classification (client tiers), product sales ranking flattening arrays with `UNNEST`, and result export to CSV.

## Key learnings
- Medallion architecture rationale: raw (immutable) → clean/typed → business-ready aggregates.
- BigQuery cost model: billing minimum per table read, columnar scanning (bytes processed vs billed), why views store no data but re-execute on every query.
- Handling nested/repeated fields (arrays) with UNNEST.
- Export strategies: direct export to Cloud Storage (requires billing) vs query results download (local CSV).

## Tech stack
BigQuery (console + Cloud Shell), SQL, Google Cloud Storage.

See the full documented walkthrough (PDF, in Catalan) in this folder