-- SQLcl, HUB_LAB. Create LAB_LAKE_CRED using your own supported storage credential.
-- Supply the current exact Iceberg metadata.json HTTPS object URLs.
WHENEVER SQLERROR EXIT SQL.SQLCODE
SET VERIFY OFF
ACCEPT fact_uri CHAR PROMPT 'Fact transactions metadata HTTPS URL: '
ACCEPT customer_uri CHAR PROMPT 'Customer dimension metadata HTTPS URL: '
ACCEPT product_uri CHAR PROMPT 'Product dimension metadata HTTPS URL: '
ACCEPT branch_uri CHAR PROMPT 'Branch dimension metadata HTTPS URL: '
ACCEPT date_uri CHAR PROMPT 'Date dimension metadata HTTPS URL: '

DECLARE
    PROCEDURE add_external(p_name VARCHAR2, p_url VARCHAR2) IS
    BEGIN
        IF NOT REGEXP_LIKE(p_url, '^https://[^[:space:]]+[.]metadata[.]json$') THEN
            RAISE_APPLICATION_ERROR(-20001, 'Expected an HTTPS Iceberg metadata file URL');
        END IF;
        DBMS_CLOUD.CREATE_EXTERNAL_TABLE(
            table_name => p_name,
            credential_name => 'LAB_LAKE_CRED',
            file_uri_list => p_url,
            format => '{"access_protocol":{"protocol_type":"iceberg"}}'
        );
    END;
BEGIN
    add_external('FACT_TRANSACTIONS', q'[&fact_uri]');
    add_external('DIM_CUSTOMERS', q'[&customer_uri]');
    add_external('DIM_PRODUCTS', q'[&product_uri]');
    add_external('DIM_BRANCHES', q'[&branch_uri]');
    add_external('DIM_DATES', q'[&date_uri]');
END;
/
UNDEFINE fact_uri customer_uri product_uri branch_uri date_uri
SELECT table_name FROM user_external_tables
WHERE table_name IN ('FACT_TRANSACTIONS','DIM_CUSTOMERS','DIM_PRODUCTS',
                     'DIM_BRANCHES','DIM_DATES')
ORDER BY table_name;
SELECT customer_id, country, region FROM dim_customers FETCH FIRST 10 ROWS ONLY;
