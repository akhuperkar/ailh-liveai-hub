-- HUB_LAB. Use a supported OCI Hadoop Iceberg catalog for the changing fixture.
-- Use the native HTTPS warehouse prefix corresponding to Spark's warehouse URI.
WHENEVER SQLERROR EXIT SQL.SQLCODE
SET VERIFY OFF
ACCEPT warehouse_https CHAR PROMPT 'OCI warehouse HTTPS prefix: '
BEGIN
    DBMS_CLOUD.CREATE_EXTERNAL_TABLE(
        table_name=>'ICEBERG_EVENTS',
        credential_name=>'LAB_LAKE_CRED',
        format=>JSON_OBJECT('access_protocol' VALUE JSON_OBJECT(
            'protocol_type' VALUE 'iceberg',
            'protocol_config' VALUE JSON_OBJECT(
                'iceberg_catalog_type' VALUE 'hadoop',
                'iceberg_warehouse' VALUE q'[&warehouse_https]',
                'iceberg_table_path' VALUE 'bench.iceberg_events'
            )
        ))
    );
END;
/
UNDEFINE warehouse_https
SELECT COUNT(*) AS events, SUM(amount) AS amount FROM iceberg_events;
