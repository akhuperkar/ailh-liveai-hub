-- Capture the SQL_ID, SQL_EXEC_ID and SQL_EXEC_START for the exact execution.
-- Add /*+ MONITOR */ immediately after the final SELECT for Oracle captures.
-- Connect as the same authorized lab user and spool a private report before sanitizing.
SET LONG 2000000 LONGCHUNKSIZE 32767 PAGESIZE 0 LINESIZE 32767
ACCEPT monitored_sql_id CHAR PROMPT 'SQL_ID: '
ACCEPT monitored_exec_id NUMBER PROMPT 'SQL_EXEC_ID: '
ACCEPT monitored_start CHAR PROMPT 'SQL_EXEC_START (YYYY-MM-DD HH24:MI:SS): '
SELECT DBMS_SQL_MONITOR.REPORT_SQL_MONITOR(
    sql_id=>q'[&monitored_sql_id]',
    sql_exec_id=>&monitored_exec_id,
    sql_exec_start=>TO_DATE(q'[&monitored_start]','YYYY-MM-DD HH24:MI:SS'),
    type=>'XML',
    report_level=>'ALL'
) FROM dual;
UNDEFINE monitored_sql_id monitored_exec_id monitored_start
