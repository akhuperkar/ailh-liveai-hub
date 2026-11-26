-- HUB_LAB only, immediately after complete refresh and parity verification.
-- Explicit package access and CREATE MATERIALIZED VIEW are prerequisites.
WHENEVER SQLERROR EXIT SQL.SQLCODE
SET TIMING ON
ALTER SESSION SET result_cache_mode=MANUAL;
ALTER SESSION SET statistics_level=ALL;
ALTER SESSION SET query_rewrite_enabled=FALSE;
@@02d-daily-query.sql
SELECT plan_table_output FROM TABLE(DBMS_XPLAN.DISPLAY_CURSOR(NULL,NULL,'ALLSTATS LAST'));

BEGIN
    DBMS_ADVANCED_REWRITE.DECLARE_REWRITE_EQUIVALENCE(
        name=>'LAB_DAILY_EQUIVALENCE',
        source_stmt=>q'[
SELECT /*+ NO_RESULT_CACHE GATHER_PLAN_STATISTICS */
       day_no, SUM(amount) AS amount_total,
       LAG(SUM(amount), 1, 0) OVER (ORDER BY day_no) AS prior_day_amount
FROM iceberg_events
GROUP BY day_no]',
        destination_stmt=>'SELECT day_no, amount_total, prior_day_amount FROM lab_daily_mv',
        validate=>TRUE,
        rewrite_mode=>'TEXT_MATCH'
    );
END;
/
ALTER SESSION SET query_rewrite_integrity=TRUSTED;
ALTER SESSION SET query_rewrite_enabled=TRUE;
@@02d-daily-query.sql
SELECT plan_table_output FROM TABLE(DBMS_XPLAN.DISPLAY_CURSOR(NULL,NULL,'ALLSTATS LAST'));
ALTER SESSION SET query_rewrite_enabled=FALSE;
BEGIN
    DBMS_ADVANCED_REWRITE.DROP_REWRITE_EQUIVALENCE('LAB_DAILY_EQUIVALENCE');
END;
/
SET TIMING OFF
