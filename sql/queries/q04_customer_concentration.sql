-- q04_customer_concentration
-- Shared Spark and Oracle workload. Use a dedicated lab schema or temporary views.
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
FROM ranked WHERE spend_rank <= 10 ORDER BY region,category,spend_rank;
