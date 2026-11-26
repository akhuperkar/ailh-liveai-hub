-- q01_rolling_customer_spend
-- Shared Spark and Oracle workload. Use a dedicated lab schema or temporary views.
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
FROM rolling GROUP BY region,category ORDER BY region,category;
