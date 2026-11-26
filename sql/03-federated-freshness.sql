-- HUB_LAB. Run the same statement at each checkpoint in the guide.
-- Keep result cache, Lake Cache and query rewrite out of this two-source proof.
ALTER SESSION SET result_cache_mode = MANUAL;
ALTER SESSION SET query_rewrite_enabled = FALSE;
ALTER SESSION SET statistics_level = ALL;
SET TIMING ON
SELECT /*+ NO_RESULT_CACHE GATHER_PLAN_STATISTICS */ a.account_id, a.segment,
       COUNT(*) AS events, SUM(e.amount) AS amount
FROM iceberg_events e
JOIN OPS_LAB.lab_accounts_read@LAB_OPS a ON a.account_id=e.account_id
WHERE a.account_id=1
GROUP BY a.account_id,a.segment;
SET TIMING OFF
SELECT plan_table_output FROM TABLE(DBMS_XPLAN.DISPLAY_CURSOR(NULL,NULL,'ALLSTATS LAST'));
