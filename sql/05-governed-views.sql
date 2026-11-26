-- HUB_LAB. Administrator precreates LAB_MANAGER_R and LAB_ANALYST_R roles.
-- Link principal already has SELECT on the limited operational projection.
WHENEVER SQLERROR EXIT SQL.SQLCODE
CREATE VIEW lab_v_manager AS
SELECT d.customer_id, a.country, a.region, a.segment, a.status,
       CAST('***@***' AS VARCHAR2(10)) AS email,
       CAST('XXXX-XXXX-XXXX' AS VARCHAR2(20)) AS card_label
FROM dim_customers d
JOIN OPS_LAB.lab_accounts_read@LAB_OPS a ON a.account_id=d.customer_id;

CREATE VIEW lab_v_analyst AS
SELECT customer_id, country, region, segment, status, email, card_label
FROM lab_v_manager WHERE country='US';

GRANT SELECT ON lab_v_manager TO LAB_MANAGER_R;
GRANT SELECT ON lab_v_analyst TO LAB_ANALYST_R;
