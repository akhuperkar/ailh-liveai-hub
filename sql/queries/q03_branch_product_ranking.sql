-- q03_branch_product_ranking
-- Shared Spark and Oracle workload. Use a dedicated lab schema or temporary views.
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
FROM branch_month ORDER BY country,mo,category;
