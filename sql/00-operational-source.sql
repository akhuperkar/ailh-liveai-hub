-- SQLcl script, connected as OPS_LAB on the operational database.
-- Precreate a separate OPS_LAB_READER account with CREATE SESSION.
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
ACCEPT customers NUMBER DEFAULT 1000 PROMPT 'Number of synthetic customers [1000]: '

CREATE TABLE lab_accounts (
    account_id NUMBER(18) PRIMARY KEY,
    country VARCHAR2(2) NOT NULL,
    region VARCHAR2(4) NOT NULL,
    segment VARCHAR2(10) NOT NULL,
    status VARCHAR2(8) NOT NULL,
    email VARCHAR2(100) NOT NULL,
    card_label VARCHAR2(20) NOT NULL
);

INSERT INTO lab_accounts
SELECT LEVEL,
       CASE MOD(LEVEL-1,4) WHEN 0 THEN 'US' WHEN 1 THEN 'IN' WHEN 2 THEN 'SG' ELSE 'GB' END,
       CASE MOD(LEVEL-1,4) WHEN 0 THEN 'AMER' WHEN 3 THEN 'EMEA' ELSE 'APAC' END,
       'STANDARD',
       CASE WHEN MOD(LEVEL,100)=0 THEN 'REVIEW' ELSE 'ACTIVE' END,
       'customer-' || LEVEL || '@example.invalid',
       'LAB-' || TO_CHAR(LEVEL,'FM000000000000')
FROM dual
WHERE &customers >= 1
CONNECT BY LEVEL <= &customers;
COMMIT;

CREATE VIEW lab_accounts_read AS
SELECT account_id, country, region, segment, status
FROM lab_accounts;

GRANT SELECT ON lab_accounts_read TO OPS_LAB_READER;
SELECT COUNT(*) AS source_customers FROM lab_accounts_read;
UNDEFINE customers
