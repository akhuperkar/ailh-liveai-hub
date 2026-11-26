-- HUB_LAB. Verify the catalog-linked ICEBERG_EVENTS reads the new committed snapshot.
WHENEVER SQLERROR EXIT SQL.SQLCODE
SET TIMING ON
BEGIN
    DBMS_MVIEW.REFRESH(list=>'LAB_DAILY_MV', method=>'C', atomic_refresh=>TRUE);
END;
/
SET TIMING OFF
SELECT day_no, amount_total, prior_day_amount FROM lab_daily_mv ORDER BY day_no;
