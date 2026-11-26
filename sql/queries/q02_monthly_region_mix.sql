-- q02_monthly_region_mix
-- Shared Spark and Oracle workload. Use a dedicated lab schema or temporary views.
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
FROM monthly ORDER BY region,category,yr,mo;
