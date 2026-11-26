-- HUB_LAB. Run on the two-event fixture before committing the Iceberg append.
WHENEVER SQLERROR EXIT SQL.SQLCODE
ALTER SESSION SET result_cache_mode = MANUAL;
ALTER SESSION SET query_rewrite_enabled = FALSE;

CREATE MATERIALIZED VIEW lab_daily_mv
BUILD IMMEDIATE
REFRESH COMPLETE ON DEMAND
AS
SELECT day_no, SUM(amount) AS amount_total,
       LAG(SUM(amount), 1, 0) OVER (ORDER BY day_no) AS prior_day_amount
FROM iceberg_events
GROUP BY day_no;

SELECT day_no, amount_total, prior_day_amount FROM lab_daily_mv ORDER BY day_no;
