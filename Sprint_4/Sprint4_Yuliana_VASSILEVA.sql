      -- ===============================================
      -- Nivell 1: Entorn i Ingesta Híbrida (Code-First)
      -- ===============================================

-- ===========================================================
-- S4_N1_Ex1: Consulta sobre Taula no otimitzada (Diagnòstic)
-- ===========================================================
SELECT t.transaction_id, t.timestamp, c.company_name
FROM sprint3_silver.transactions_clean t
JOIN sprint3_silver.companies_clean c
  ON t.business_id = c.company_id
WHERE DATE(t.timestamp) = '2022-03-12'
  AND c.country = 'Germany';
-- ===============================
-- S4_N1_Ex2: Partition & Cluster
-- ===============================
  -- Pas 1
CREATE OR REPLACE TABLE sprint3_silver.transactions_recent AS
SELECT * EXCEPT(timestamp),
TIMESTAMP_SUB(CURRENT_TIMESTAMP(),
INTERVAL CAST(RAND()*50 AS INT64) DAY) AS timestamp
FROM sprint3_silver.transactions_clean;
  -- Pas 2
CREATE OR REPLACE TABLE sprint3_gold.fact_transactions_optimized
PARTITION BY DATE(timestamp)
CLUSTER BY business_id AS
  SELECT * FROM sprint3_silver.transactions_recent;
-- ========================================
-- S4_N1_Ex3: La Prova del Cotó (Benchmark)
-- ========================================
  -- Pas 1 (Taula no optimitzada)
SELECT t.transaction_id, t.timestamp, c.company_name
FROM sprint3_silver.transactions_recent t
JOIN sprint3_silver.companies_clean c
  ON t.business_id = c.company_id
WHERE DATE(t.timestamp) >= DATE_SUB(CURRENT_DATE(),
  INTERVAL 30 DAY);
  -- Pas 2 (Taula optimitzada)
SELECT t.transaction_id, t.timestamp, c.company_name
FROM sprint3_gold.fact_transactions_optimized t
JOIN sprint3_silver.companies_clean c
  ON t.business_id = c.company_id
WHERE DATE(t.timestamp) >= DATE_SUB(CURRENT_DATE(),
  INTERVAL 30 DAY);
-- =================================================
-- S4_N1_Ex4: Smart Caching (Vistes Materialitzades)
-- =================================================
  -- Query de creació
CREATE OR REPLACE MATERIALIZED VIEW sprint3_gold.mv_daily_sales AS 
  SELECT DATE(timestamp) AS data, 
    SUM(amount) AS vendes_totals 
  FROM sprint3_gold.fact_transactions_optimized 
  GROUP BY data;
  -- Query de comprovació
SELECT * 
FROM sprint3_gold.mv_daily_sales 
ORDER BY data;

      -- ==============================
      -- Nivell 2: SQL Analític Avançat
      -- ==============================

-- ==============================================================
-- S4_N2_Ex1: Perfilat Clients VIP (Mètriques Agregades amb CTEs)
-- ==============================================================
  -- Bloc 1: CTE amb les mètriques de compra per usuari
WITH VIP_Stats AS (
  SELECT t.user_id,
    SUM(t.amount) AS total_gastat,
    COUNT(*) AS num_compres,
    ROUND(AVG(t.amount), 2) AS tiquet_mig,
    MAX(t.amount) AS max_compra
  FROM sprint3_silver.transactions_clean t
  WHERE t.declined = 0                    -- Només transaccions realitzades - afegit en 2na execució
  GROUP BY t.user_id
  HAVING SUM(t.amount) > 500 )            -- Filtre VIP - despesa acumuladoa
  -- Bloc 2: creuament amb user_combined i ordre per despesa total
SELECT vs.user_id,
  CONCAT(uc.name, ' ', uc.surname) AS nom_complet,
  uc.email, vs.num_compres, vs.tiquet_mig, vs.max_compra, vs.total_gastat
FROM VIP_Stats vs
JOIN sprint3_silver.users_combined uc
  ON vs.user_id = uc.user_id
ORDER BY vs.total_gastat DESC;
-- ================================================================
-- S4_N2_Ex2: Anàlisi de Tendències (Window Functions sobre Vistes)
-- ================================================================
SELECT data, vendes_totals AS Vendes_Avui,
LAG(vendes_totals, 1) OVER (ORDER BY data) AS Vendes_Ahir,
ROUND(SAFE_DIVIDE(
    vendes_totals - LAG(vendes_totals, 1) OVER (ORDER BY data),
    LAG(vendes_totals, 1) OVER (ORDER BY data)
  ) * 100, 2) AS Diff_Percentual
FROM `sprint3-analytics-yuliana.sprint3_gold.mv_daily_sales`
ORDER BY data;
-- =========================================================
-- S4_N2_Ex3: Totals Acumulats (Running Totals sobre Vistes)
-- =========================================================
SELECT data, ROUND(vendes_totals, 2) AS Vendes_Dia,
 ROUND(SUM(vendes_totals) OVER (
  PARTITION BY EXTRACT(YEAR FROM data) 
  ORDER BY data 
  ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW), 2) AS Vendes_Acumulades_YTD
FROM sprint3_gold.mv_daily_sales
ORDER BY data;
-- ==============================================================
-- S4_N2_Ex4: Fidelització i Valor del Client (Filtratge Avançat)
-- ==============================================================
WITH ranked AS (
  SELECT user_id, timestamp, amount,
  ROW_NUMBER() OVER (PARTITION BY user_id ORDER BY timestamp) AS row_num
  FROM sprint3_silver.transactions_clean
  WHERE declined = 0
  QUALIFY row_num <= 3)
SELECT r.user_id,
  CONCAT(uc.name, ' ', uc.surname) AS nom_complet,
  uc.email,
  MAX(CASE WHEN r.row_num = 3 THEN r.amount END) AS import_tercera_compra,
  MAX(CASE WHEN r.row_num = 3 THEN r.timestamp END) AS data_tercera_compra,
  ROUND(AVG(r.amount), 2) AS tiquet_mig_3primeres
FROM ranked r
JOIN sprint3_silver.users_combined uc
  ON r.user_id = uc.user_id
GROUP BY r.user_id, nom_complet, uc.email
HAVING MAX(row_num) = 3;

      -- =========================================================
      -- Nivell 3: Analytics Engineering (Arrays & Automatització)
      -- =========================================================

-- =========================================================
-- S4_N3_Ex1: Desanidament i Aplanament de Dades (Unnesting)
-- =========================================================
CREATE OR REPLACE TABLE sprint3_gold.dim_transactions_flat AS
SELECT
    t.transaction_id,
    t.timestamp,
    t.amount AS total_ticket,                     -- total global, repetit a les 3 files
    pid AS product_sku,                           -- element desplegat
    p.name AS product_name,
    p.price AS product_price
FROM sprint3_silver.transactions_clean t
CROSS JOIN UNNEST(t.product_ids) AS pid
JOIN sprint3_silver.products_clean p
    ON pid = p.product_id;                        -- mateix tipus (INT64) als dos costats; sense GROUP BY: volem resutat línia a línia
-- ===================================================
-- S4_N3_Ex2: El Rànquing de Vendes (Agregació Simple)
-- ===================================================
SELECT
    product_name,
    COUNT(*) AS unitats_venudes
FROM sprint3_gold.dim_transactions_flat
GROUP BY product_name
ORDER BY unitats_venudes DESC
LIMIT 5;
-- ======================================================
-- S4_N3_Ex3: Automatització del Pipeline i Visualització
-- ======================================================
  -- Creació de la funció
CREATE OR REPLACE FUNCTION `sprint3-analytics-yuliana.sprint3_gold.calculate_tax`(amount FLOAT64)
RETURNS FLOAT64
AS (ROUND(amount * 1.21, 2)
);
  -- Validació de la funció
SELECT `sprint3-analytics-yuliana.sprint3_gold.calculate_tax`(147.53) AS preu_amb_iva;
  -- Creació CTAS v2
CREATE OR REPLACE TABLE sprint3_gold.dim_transactions_flat AS
SELECT
    t.transaction_id,
    t.timestamp,
    t.amount AS total_ticket,                                       -- total global, repetit a cada fila del tiquet
    pid AS product_sku,                                             -- element desanidat de l'array
    p.name AS product_name,
    p.price AS product_price,
    sprint3_gold.calculate_tax(p.price) AS product_price_tax_inc    -- crida a la UDF: ruta dataset.funció
FROM sprint3_silver.transactions_clean t
CROSS JOIN UNNEST(t.product_ids) AS pid                             -- desanida l'array: una fila per producte venut
JOIN sprint3_silver.products_clean p
    ON pid = p.product_id;                                          -- mateix tipus (INT64) als dos costats: no cal conversió

  -- Camp calculat scorecard Tiquet Mig (amb IVA) - Punt 1
SUM(product_price_tax_inc) / COUNT_DISTINCT(transaction_id)

  -- Camp calculat IVA Recaptat a taula Top 10 Productes - Punt 3
SUM(product_price_tax_inc) - SUM(product_price)

  -- Enllaç presentació Data Studio: https://datastudio.google.com/s/nFBNLNKhMFY
