-- SQLcl, HUB_LAB. Provision and verify LAB_OPS_CRED first.
-- This branch assumes an Autonomous TLS source reachable on its private endpoint.
-- Use the documented wallet/endpoint procedure when this topology differs.
WHENEVER SQLERROR EXIT SQL.SQLCODE
SET VERIFY OFF
ACCEPT ops_host CHAR PROMPT 'Operational TLS hostname: '
ACCEPT ops_service CHAR PROMPT 'Operational TLS service name: '
BEGIN
    DBMS_CLOUD_ADMIN.CREATE_DATABASE_LINK(
        db_link_name => 'LAB_OPS',
        hostname => q'[&ops_host]',
        port => '1521',
        service_name => q'[&ops_service]',
        credential_name => 'LAB_OPS_CRED',
        directory_name => NULL,
        private_target => TRUE
    );
END;
/
UNDEFINE ops_host ops_service
SELECT account_id, country, region
FROM OPS_LAB.lab_accounts_read@LAB_OPS FETCH FIRST 10 ROWS ONLY;
