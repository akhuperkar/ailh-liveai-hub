-- Bind these values after validating the request and resolving the caller server-side.
-- :analyst_scope is assigned by the API (1 for Analyst, 0 for Manager).
-- This fixed read-only template accepts filters and has no identifier interpolation.
SELECT a.region, p.category, a.segment AS customer_segment,
       SUM(t.amount) AS total_spend, AVG(t.amount) AS avg_amount,
       COUNT(*) AS transactions
FROM hub_lab.fact_transactions t
JOIN hub_lab.dim_products p ON p.product_id=t.product_id
JOIN hub_lab.lab_v_manager a ON a.customer_id=t.customer_id
WHERE (:analyst_scope=0 OR (:analyst_scope=1 AND a.country='US'))
  AND a.region=:region AND p.category=:category AND t.amount>=:min_spend
  AND t.tx_date>=DATE '2026-08-01' AND t.tx_date<DATE '2026-11-01'
GROUP BY a.region,p.category,a.segment
ORDER BY a.region,p.category,a.segment;
