          -- =============================================
          -- S3_N1 - Entorn i Ingesta Híbrida (Code-First)
          -- =============================================

-- ===============================================
-- S3_N1_Ex1: Creació projecte a Big Query
-- Creat per la UI, només deixo constancia de com s'hauria fet via CLI
-- gcloud projects create sprint3-analytics-yuliana
-- ===============================================

-- ==============================================
-- S3_N1_Ex2: Ingesta Capa Bronze (Connexió DDL)
-- ==============================================
-- 1. transactions_raw — delimitador ';'
CREATE EXTERNAL TABLE sprint3_bronze.transactions_raw
OPTIONS (
  format = 'CSV',
  field_delimiter = ';',
  uris = ['gs://bootcamp-data-analytics-public/ERP/transactions.csv']
);
-- Comprovació
SELECT *
FROM `sprint3-analytics-yuliana`.sprint3_bronze.transactions_raw
LIMIT 10;
-- 2. american_users_raw — estàndard
CREATE OR REPLACE EXTERNAL TABLE sprint3_bronze.american_users_raw
OPTIONS (
  format = 'CSV',
  uris = ['gs://bootcamp-data-analytics-public/CRM/american_users.csv']
);
-- 3. european_users_raw — estàndard
CREATE OR REPLACE EXTERNAL TABLE sprint3_bronze.european_users_raw
OPTIONS (
  format = 'CSV',
  uris = ['gs://bootcamp-data-analytics-public/CRM/european_users.csv']
);
-- 4. credit_cards_raw — estàndard
CREATE OR REPLACE EXTERNAL TABLE sprint3_bronze.credit_cards_raw
OPTIONS (
  format = 'CSV',
  uris = ['gs://bootcamp-data-analytics-public/CRM/credit_cards.csv']
);
-- Comprovació 5 taules externes a sprint3_bronze
SELECT table_name
FROM `sprint3-analytics-yuliana`.sprint3_bronze.INFORMATION_SCHEMA.TABLES
ORDER BY table_name;
-- Inspecció ràpida: prova per llegir el fitxer amb inferència automàtica, comprovant 1ª fila (capçaleres)
CREATE OR REPLACE EXTERNAL TABLE sprint3_bronze.companies_probe
OPTIONS (
  format = 'CSV',
  uris = ['gs://bootcamp-data-analytics-public/ERP/companies.csv']
);
-- Comprovacio 1ª fila per noms capçaleres columnes
SELECT * FROM sprint3_bronze.companies_probe LIMIT 1;
-- 5. companies_raw — esquema definit manualment (tot STRING)
CREATE EXTERNAL TABLE sprint3_bronze.companies_raw (
  company_id STRING,
  company_name STRING,
  phone STRING,
  email STRING,
  country STRING,
  website STRING
)
OPTIONS (
  format = 'CSV',
  uris = ['gs://bootcamp-data-analytics-public/ERP/companies.csv'],
  skip_leading_rows = 1
);
-- Comprovació de companies_raw abans d'eliminar taula _probe
SELECT * FROM sprint3_bronze.companies_raw LIMIT 5;
-- Esborrat taula provisional
DROP EXTERNAL TABLE sprint3_bronze.companies_probe;
-- Comprovació final 5 taules
SELECT table_name
FROM `sprint3-analytics-yuliana`.sprint3_bronze.INFORMATION_SCHEMA.TABLES
ORDER BY table_name;

-- ==============================================
-- S3_N1_Ex3: Càrrega de Dades Locals (Upload)
-- ==============================================
-- Càrrega dades locals via UPLOAD documentada al pdf global

-- ==============================================
-- S3_N1_Ex4: Arquitectura i Rendiment
  -- Materialització de Dades (Assistit per IA)
-- ==============================================
CREATE OR REPLACE TABLE `sprint3-analytics-yuliana.sprint3_bronze.transactions_raw_native`
AS
SELECT * FROM `sprint3-analytics-yuliana.sprint3_bronze.transactions_raw`

-- Càlculs costos taula nativa
SELECT * FROM `sprint3-analytics-yuliana.sprint3_bronze.transactions_raw_native`

SELECT * FROM `sprint3-analytics-yuliana.sprint3_bronze.transactions_raw_native` LIMIT 10

SELECT id FROM `sprint3-analytics-yuliana.sprint3_bronze.transactions_raw_native`

-- Càlculs costos taula externa
SELECT * FROM `sprint3-analytics-yuliana.sprint3_bronze.transactions_raw`

-- ==============================================
-- S3_N1_Ex5: Adaptació de Sintaxi (Reporting)
-- ==============================================
-- Consulta dels 5 dies amb més ingressos de l'any 2021
-- Amb extracció de la data del camp TIMESTAMP
SELECT DATE(timestamp) AS day,
       ROUND(SUM(amount), 2) AS total_income
FROM `sprint3-analytics-yuliana.sprint3_bronze.transactions_raw_native`
WHERE EXTRACT(YEAR FROM timestamp) = 2021
GROUP BY day
ORDER BY total_income DESC
LIMIT 5;

-- ==============================
-- S3_N1_Ex6: Consultes Complexes
-- ==============================
-- Nom, país i data de les transaccions realitzades per empreses 
-- amb operacions entre 100 i 200 euros en alguna d'aquestes dates: 29-04-2015, 20-07-2018 o 13-03-2024
SELECT c.company_name, c.company_id, c.country, t.timestamp
FROM `sprint3-analytics-yuliana.sprint3_bronze.transactions_raw_native` AS t
JOIN `sprint3-analytics-yuliana.sprint3_bronze.companies_raw` AS c
  ON t.business_id = c.company_id
WHERE DATE(t.timestamp) IN ('2015-04-29', '2018-07-20', '2024-03-13')
  AND t.amount BETWEEN 100 AND 200
ORDER BY t.timestamp, c.company_name;

              -- ====================================
              -- S3_N2 - Neteja i Transformació (ELT)
              -- ====================================

-- =============================================
-- S3_N2_Ex1: Neteja de Productes (Data Quality)
-- =============================================
-- Neteja de Productes (Data Quality): Estandardització de Noms, Neteja d'IDs, Garantia de Preu i altres columnes
CREATE OR REPLACE TABLE `sprint3-analytics-yuliana.sprint3_silver.products_clean` AS
SELECT 
id AS product_id,
product_name AS name,
price, 
colour,
weight,
CAST(REPLACE(warehouse_id, 'WH-', '') AS INT64) AS warehouse_id,
category,
brand,
cost,
launch_date
FROM `sprint3-analytics-yuliana.sprint3_bronze.products_raw`

SELECT * FROM `sprint3-analytics-yuliana.sprint3_silver.products_clean`
LIMIT 5;
-- ======================================================
-- S3_N2_Ex2: Creació de Transaccions Netes (Capa Silver)
-- ======================================================
-- S3_N2_Ex2: Creació de Transaccions Netes (Capa Silver)
  -- Una sola query agrupant totes les correccions:
    -- 1 Estandardització de Noms
    -- 2 Robustesa en Imports
    -- 3 Dates Reals
    -- 4 Coordenades
    -- 5 Desglose de Productos
      -- Com la resta de camps queden igual, no s'inclouen: card_id,business_id,declined i user_id

CREATE OR REPLACE TABLE `sprint3-analytics-yuliana.sprint3_silver.transactions_clean` AS
SELECT
  id AS transaction_id,                             -- regla 1
  IFNULL(SAFE_CAST(amount AS FLOAT64), 0) AS amount, -- regla 2
  SAFE_CAST(timestamp AS TIMESTAMP) AS timestamp,   -- regla 3
  SAFE_CAST(lat AS FLOAT64) AS lat,                 -- regla 4
  SAFE_CAST(longitude AS FLOAT64) AS longitude,     -- regla 4
  ARRAY(
    SELECT SAFE_CAST(x AS INT64)
    FROM UNNEST(SPLIT(product_ids, ', ')) AS x
  ) AS product_ids,                                  -- regla 5
  card_id,
  business_id,
  declined,
  user_id
FROM `sprint3-analytics-yuliana.sprint3_bronze.transactions_raw`


-- No executada per estalviar costos.  Taula nova comprovada amb el seu esquema i la vista prèvia
SELECT * FROM `sprint3-analytics-yuliana.sprint3_silver.transactions_clean`
LIMIT 5
-- =======================================
-- S3_N2_Ex3: Unificació d'Usuaris (UNION)
-- =======================================
CREATE OR REPLACE TABLE `sprint3-analytics-yuliana.sprint3_silver.users_combined` AS
SELECT id AS user_id,
name,
surname,
phone,
email,
birth_date,
country,
city,
postal_code,
address,
'american' AS origin
FROM `sprint3-analytics-yuliana.sprint3_bronze.american_users_raw`
UNION ALL
SELECT id AS user_id,
name,
surname,
phone,
email,
birth_date,
country,
city,
postal_code,
address,
'european' AS origin
FROM`sprint3-analytics-yuliana.sprint3_bronze.european_users_raw`
-- ==========================================================
-- S3_N2_Ex4: Materialització Companyies i Targetes de Crèdit
-- ==========================================================

  -- 1. Taula companies
CREATE OR REPLACE TABLE `sprint3-analytics-yuliana.sprint3_silver.companies_clean` AS
SELECT *
FROM `sprint3-analytics-yuliana.sprint3_bronze.companies_raw`;

  -- 2. Taula credit_cards
CREATE OR REPLACE TABLE `sprint3-analytics-yuliana.sprint3_silver.credit_cards_clean` AS
SELECT id AS card_id,
       user_id,
       iban,
       pan,
       pin,
       cvv,
       track1,
       track2,
       expiring_date
FROM `sprint3-analytics-yuliana.sprint3_bronze.credit_cards_raw`;

              -- ==========================================
              -- S3_N3 - Presentació Dades i Creació Vistes
              -- ==========================================

-- ====================================================
-- S3_N3_Ex1: La Vista de Màrqueting (Lògica de Negoci)
-- ====================================================

  -- Creació vista
CREATE OR REPLACE VIEW `sprint3-analytics-yuliana.sprint3_gold.v_marketing_kpis` AS           -- nom vista nova
SELECT c.company_name,c.phone, c.country,
  AVG(t.amount) AS avg_purchase,                                                              -- funció càlcul mitjana indicada
  CASE WHEN AVG(t.amount) > 260 THEN 'Premium' ELSE 'Standard' END AS client_tier             -- columna calculada, Premium vs Standard
FROM `sprint3-analytics-yuliana.sprint3_silver.transactions_clean` t
JOIN `sprint3-analytics-yuliana.sprint3_silver.companies_clean` c
  ON t.business_id = c.company_id
GROUP BY c.company_name, c.phone, c.country;

  -- Consulta: mostra clients "Premium" primer i, dins d'aquests, els que tinguin major mitjana de compra
SELECT
  company_name,
  avg_purchase,
  client_tier
FROM
  `sprint3-analytics-yuliana`.sprint3_gold.v_marketing_kpis
ORDER BY client_tier DESC, avg_purchase DESC;
-- ====================================================
-- S3_N3_Ex2: Rànquing Productes (Potència dels Arrays)
-- ====================================================
CREATE OR REPLACE TABLE `sprint3-analytics-yuliana.sprint3_gold.product_sales_ranking` AS
SELECT p.product_id,
       p.name,
       p.price,
       p.colour,
       COUNT(pid) AS total_sold                                       -- no poso * per no comptar NULL del LEFT JOIN
FROM `sprint3-analytics-yuliana.sprint3_silver.products_clean` p
LEFT JOIN (
  SELECT pid
  FROM `sprint3-analytics-yuliana.sprint3_silver.transactions_clean` t,
       UNNEST(t.product_ids) AS pid
) f
  ON f.pid = p.product_id
GROUP BY p.product_id, p.name, p.price, p.colour
ORDER BY total_sold DESC;
-- ==================================
-- S3_N3_Ex3: Exportació de Resultats
-- ==================================
SELECT *
FROM `sprint3-analytics-yuliana.sprint3_gold.product_sales_ranking`
ORDER BY total_sold DESC;

  -- La taula en csv es pot veure al mateix repositori Sprint· a Github

-- === FIN ===