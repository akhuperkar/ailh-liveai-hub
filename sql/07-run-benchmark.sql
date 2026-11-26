-- HUB_LAB, MEDIUM. Use the selected configured direct or cached mode.
-- SQLcl elapsed time includes client work. Record the boundary and use the same settings per mode.
WHENEVER SQLERROR EXIT SQL.SQLCODE
ALTER SESSION SET result_cache_mode=MANUAL;
ALTER SESSION SET query_rewrite_enabled=FALSE;
SET TIMING ON
@@queries/q01_rolling_customer_spend.sql
@@queries/q02_monthly_region_mix.sql
@@queries/q03_branch_product_ranking.sql
@@queries/q04_customer_concentration.sql
@@queries/q05_daily_trend_change.sql
SET TIMING OFF
