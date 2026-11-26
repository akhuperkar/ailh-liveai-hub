-- 26ai HUB_LAB, LOW service for cache maintenance. Review quota and storage first.
-- Run once per new schema, after the direct control. Retain errors and reconcile before retry.
WHENEVER SQLERROR EXIT SQL.SQLCODE
SET TIMING ON
DECLARE
    l_owner VARCHAR2(128) := SYS_CONTEXT('USERENV','SESSION_USER');
    l_tables SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST(
        'FACT_TRANSACTIONS','DIM_CUSTOMERS','DIM_PRODUCTS','DIM_BRANCHES','DIM_DATES'
    );
BEGIN
    FOR i IN 1..l_tables.COUNT LOOP
        DBMS_EXT_TABLE_CACHE.CREATE_CACHE(owner=>l_owner, table_name=>l_tables(i));
        DBMS_EXT_TABLE_CACHE.ADD_TABLE(owner=>l_owner, table_name=>l_tables(i), async=>FALSE);
        DBMS_EXT_TABLE_CACHE.VALIDATE(owner=>l_owner, table_name=>l_tables(i), raise_errors=>TRUE);
    END LOOP;
END;
/
SET TIMING OFF
SELECT external_table_name, cached, disabled
FROM user_external_tab_caches ORDER BY external_table_name;
