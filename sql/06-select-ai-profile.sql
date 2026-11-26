-- SQLcl, authenticated restricted lab user with DBMS_CLOUD_AI access.
-- Choose the view granted to this user. Use your approved OCI model and tenancy policy.
WHENEVER SQLERROR EXIT SQL.SQLCODE
SET VERIFY OFF
ACCEPT governed_view CHAR PROMPT 'Granted HUB_LAB view (LAB_V_ANALYST or LAB_V_MANAGER): '
ACCEPT ai_region CHAR PROMPT 'OCI GenAI region: '
ACCEPT ai_model CHAR PROMPT 'Model identifier: '
ACCEPT ai_compartment CHAR PROMPT 'Compartment identifier: '

DECLARE
    l_view VARCHAR2(30) := UPPER(q'[&governed_view]');
    l_attributes JSON_OBJECT_T := JSON_OBJECT_T();
    l_objects JSON_ARRAY_T := JSON_ARRAY_T();
    l_object JSON_OBJECT_T := JSON_OBJECT_T();
BEGIN
    IF l_view NOT IN ('LAB_V_ANALYST','LAB_V_MANAGER') THEN
        RAISE_APPLICATION_ERROR(-20003,'Choose a supported governed view');
    END IF;
    l_attributes.put('provider','oci');
    l_attributes.put('credential_name','OCI$RESOURCE_PRINCIPAL');
    l_attributes.put('region',q'[&ai_region]');
    l_attributes.put('model',q'[&ai_model]');
    l_attributes.put('oci_compartment_id',q'[&ai_compartment]');
    l_object.put('owner','HUB_LAB');
    l_object.put('name',l_view);
    l_objects.append(l_object);
    l_attributes.put('object_list',l_objects);
    DBMS_CLOUD_AI.CREATE_PROFILE(profile_name=>'LAB_CUSTOMER_AI',attributes=>l_attributes.to_clob);
END;
/
UNDEFINE governed_view ai_region ai_model ai_compartment
SELECT DBMS_CLOUD_AI.GENERATE(
  prompt=>'How many customers are in each country?',
  profile_name=>'LAB_CUSTOMER_AI',action=>'showsql'
) AS proposed_sql FROM dual;
