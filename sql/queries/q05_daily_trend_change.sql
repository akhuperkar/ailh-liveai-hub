-- q05_daily_trend_change
-- Shared Spark and Oracle workload. Use a dedicated lab schema or temporary views.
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
FROM trend GROUP BY region,category ORDER BY region,category;
