# Select AI prompts and validation

Set up [the Select AI profile](../sql/06-select-ai-profile.sql) for each restricted user. Pick the authorized Hub view for that profile. Use `showsql` to read the proposed statement, then execute an approved read-only query as the same database user. The data grants and governed views enforce the role.

| Try asking | Review the generated SQL for | Expected shape |
|---|---|---|
| How many customers are in each country? | Group by country on the authorized view | Manager has four countries. Analyst has US only. |
| Count review-status customers by region. | A status filter and grouping by region | One row per visible region with matching customers. |
| Show customer counts by country and status. | Both grouping columns and a count | One row per country and status in the role's scope. |
| List regions by customer count, highest first. | Group count and descending order | Region totals in the caller's scope. |
| Count review-status customers in the US. | Country and status filters | One integer within the role's accessible data. |

For the first prompt, a valid Manager query has this shape:

```sql
SELECT country, COUNT(*) AS customers
FROM hub_lab.lab_v_manager
GROUP BY country
ORDER BY country;
```

With the quickstart's 1,000 accounts, the Manager query returns 250 for each of GB, IN, SG and US. Use `LAB_V_ANALYST` for the Analyst role to return 250 US accounts only. The article's screenshot shows the 10,000-account fixture and therefore four groups of 2,500.

A result check should compare the role, query columns, row count, and values. Record SQL generation separately from query execution if you time the interaction. [Oracle Select AI](https://docs.oracle.com/en/cloud/paas/autonomous-database/serverless/adbsb/select-ai-about.html)
