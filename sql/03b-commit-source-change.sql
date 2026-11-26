-- OPS_LAB only. Run once after the baseline and Iceberg-append queries.
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
BEGIN
    UPDATE lab_accounts SET segment='PRIORITY'
    WHERE account_id=1 AND segment='STANDARD';
    IF SQL%ROWCOUNT <> 1 THEN
        RAISE_APPLICATION_ERROR(-20002,'Expected one unmodified source account');
    END IF;
    COMMIT;
END;
/
