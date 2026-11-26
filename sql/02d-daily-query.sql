SELECT /*+ NO_RESULT_CACHE GATHER_PLAN_STATISTICS */
       day_no, SUM(amount) AS amount_total,
       LAG(SUM(amount), 1, 0) OVER (ORDER BY day_no) AS prior_day_amount
FROM iceberg_events
GROUP BY day_no;
