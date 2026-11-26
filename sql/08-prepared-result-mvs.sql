-- HUB_LAB. Benchmark stage for precomputed results, in a fresh lab schema.
-- Execute and record build time separately from the five subsequent read controls.
WHENEVER SQLERROR EXIT SQL.SQLCODE
SET TIMING ON

CREATE MATERIALIZED VIEW lab_mv_q01
BUILD IMMEDIATE REFRESH COMPLETE ON DEMAND
AS
WITH daily AS (
 SELECT c.region, p.category, t.customer_id, t.tx_date,
        SUM(t.amount) AS total_spend, AVG(t.amount) AS daily_avg,
        COUNT(*) AS txn_count
 FROM FACT_TRANSACTIONS t
 JOIN DIM_CUSTOMERS c ON c.customer_id=t.customer_id
 JOIN DIM_PRODUCTS p ON p.product_id=t.product_id
 JOIN DIM_BRANCHES b ON b.branch_id=t.branch_id
 JOIN DIM_DATES d ON d.date_value=t.tx_date
 WHERE t.tx_date >= DATE '2026-08-01' AND t.tx_date < DATE '2026-11-01'
 GROUP BY c.region,p.category,t.customer_id,t.tx_date
), rolling AS (
 SELECT region,category,customer_id,tx_date,total_spend,txn_count,
        SUM(total_spend) OVER (PARTITION BY customer_id,category ORDER BY tx_date
          ROWS BETWEEN 6 PRECEDING AND CURRENT ROW) AS rolling_7_observations,
        AVG(daily_avg) OVER (PARTITION BY region,category) AS avg_customer_day
 FROM daily
)
SELECT region,category,SUM(total_spend) AS total_spend,
       SUM(txn_count) AS txn_count,
       SUM(total_spend)/SUM(txn_count) AS avg_transaction,
       MAX(rolling_7_observations) AS max_rolling_spend,
       MAX(avg_customer_day) AS mean_customer_day_avg
FROM rolling GROUP BY region,category;

CREATE MATERIALIZED VIEW lab_mv_q02
BUILD IMMEDIATE REFRESH COMPLETE ON DEMAND
AS
WITH monthly AS (
 SELECT c.region,p.category,EXTRACT(YEAR FROM t.tx_date) AS yr,
        EXTRACT(MONTH FROM t.tx_date) AS mo,
        SUM(t.amount) AS spend,AVG(t.amount) AS avg_amount,COUNT(*) AS transactions
 FROM FACT_TRANSACTIONS t
 JOIN DIM_CUSTOMERS c ON c.customer_id=t.customer_id
 JOIN DIM_PRODUCTS p ON p.product_id=t.product_id
 JOIN DIM_BRANCHES b ON b.branch_id=t.branch_id
 JOIN DIM_DATES d ON d.date_value=t.tx_date
 WHERE t.tx_date >= DATE '2026-08-01' AND t.tx_date < DATE '2026-11-01'
 GROUP BY c.region,p.category,EXTRACT(YEAR FROM t.tx_date),EXTRACT(MONTH FROM t.tx_date)
)
SELECT region,category,yr,mo,spend,avg_amount,transactions,
 SUM(spend) OVER(PARTITION BY region,category ORDER BY yr,mo ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS cumulative_spend,
 AVG(avg_amount) OVER(PARTITION BY region ORDER BY yr,mo,category ROWS BETWEEN 2 PRECEDING AND CURRENT ROW) AS rolling_avg
FROM monthly;

CREATE MATERIALIZED VIEW lab_mv_q03
BUILD IMMEDIATE REFRESH COMPLETE ON DEMAND
AS
WITH branch_month AS (
 SELECT b.country,p.category,EXTRACT(MONTH FROM t.tx_date) AS mo,
        SUM(t.amount) AS spend,AVG(t.amount) AS avg_amount,COUNT(*) AS transactions
 FROM FACT_TRANSACTIONS t
 JOIN DIM_CUSTOMERS c ON c.customer_id=t.customer_id
 JOIN DIM_PRODUCTS p ON p.product_id=t.product_id
 JOIN DIM_BRANCHES b ON b.branch_id=t.branch_id
 JOIN DIM_DATES d ON d.date_value=t.tx_date
 WHERE t.tx_date >= DATE '2026-08-01' AND t.tx_date < DATE '2026-11-01'
 GROUP BY b.country,p.category,EXTRACT(MONTH FROM t.tx_date)
)
SELECT country,category,mo,spend,avg_amount,transactions,
 DENSE_RANK() OVER(PARTITION BY country,mo ORDER BY spend DESC) AS category_rank,
 SUM(spend) OVER(PARTITION BY country ORDER BY mo,category ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS cumulative_spend
FROM branch_month;

CREATE MATERIALIZED VIEW lab_mv_q04
BUILD IMMEDIATE REFRESH COMPLETE ON DEMAND
AS
WITH customer_totals AS (
 SELECT c.region,p.category,t.customer_id,SUM(t.amount) AS spend,
        AVG(t.amount) AS avg_amount,COUNT(*) AS transactions
 FROM FACT_TRANSACTIONS t
 JOIN DIM_CUSTOMERS c ON c.customer_id=t.customer_id
 JOIN DIM_PRODUCTS p ON p.product_id=t.product_id
 JOIN DIM_BRANCHES b ON b.branch_id=t.branch_id
 JOIN DIM_DATES d ON d.date_value=t.tx_date
 WHERE t.tx_date >= DATE '2026-08-01' AND t.tx_date < DATE '2026-11-01'
   AND c.region IN ('APAC','AMER')
 GROUP BY c.region,p.category,t.customer_id
), ranked AS (
 SELECT region,category,customer_id,spend,avg_amount,transactions,
        CASE WHEN spend >= 100000 THEN 'HIGH' ELSE 'STANDARD' END AS customer_tier,
        ROW_NUMBER() OVER(PARTITION BY region,category ORDER BY spend DESC,customer_id) AS spend_rank,
        SUM(spend) OVER(PARTITION BY region,category) AS region_category_spend
 FROM customer_totals
)
SELECT region,category,customer_id,spend,avg_amount,transactions,customer_tier,spend_rank,region_category_spend
FROM ranked WHERE spend_rank <= 10;

CREATE MATERIALIZED VIEW lab_mv_q05
BUILD IMMEDIATE REFRESH COMPLETE ON DEMAND
AS
WITH daily AS (
 SELECT c.region,p.category,t.tx_date,SUM(t.amount) AS spend,
        AVG(t.amount) AS avg_amount,COUNT(*) AS transactions
 FROM FACT_TRANSACTIONS t
 JOIN DIM_CUSTOMERS c ON c.customer_id=t.customer_id
 JOIN DIM_PRODUCTS p ON p.product_id=t.product_id
 JOIN DIM_BRANCHES b ON b.branch_id=t.branch_id
 JOIN DIM_DATES d ON d.date_value=t.tx_date
 WHERE t.tx_date >= DATE '2026-08-01' AND t.tx_date < DATE '2026-11-01'
 GROUP BY c.region,p.category,t.tx_date
), trend AS (
 SELECT region,category,tx_date,spend,avg_amount,transactions,
 LAG(spend) OVER(PARTITION BY region,category ORDER BY tx_date) AS previous_spend,
 AVG(spend) OVER(PARTITION BY region,category ORDER BY tx_date ROWS BETWEEN 6 PRECEDING AND CURRENT ROW) AS rolling_avg
 FROM daily
)
SELECT region,category,SUM(spend) AS spend,AVG(avg_amount) AS avg_amount,
 SUM(transactions) AS transactions,MAX(rolling_avg) AS max_rolling_avg,
 SUM(CASE WHEN previous_spend IS NOT NULL AND spend > previous_spend THEN 1 ELSE 0 END) AS increasing_days
FROM trend GROUP BY region,category;
SET TIMING OFF
