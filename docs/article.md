# What I learned testing live data federation with Oracle Autonomous AI Lakehouse Live AI Hub

*Six hands-on experiments with Iceberg, an operational database, secure APIs, and natural-language SQL.*

![Editorial illustration of two independent data sources connected to one query hub](../assets/cover.png)

*Concept illustration of an Iceberg lake and an operational database feeding one query hub. Created with ImageGen.*

I started with a question our customers run into often. If transaction history lives in Iceberg and current account status lives in an operational database, can I answer a question across both before building a pipeline to bring them together?

Then I asked what happens when the same analysis runs every day. Could I make those reads faster and still tell when an answer reflected a new source change? I worked through six experiments, using the same Hub to run queries, check access, and generate SQL from a question in plain language.

## What Live AI Hub brings together

Oracle Autonomous AI Lakehouse provides Live AI Hub to drive immediate and impactful outcomes. Live AI Hub gives me one place to query data from connected systems into a single analysis without needing to consolidate it. I used it to join transaction history in object storage with current account information in Oracle. [Oracle AI Lakehouse overview](https://www.oracle.com/autonomous-database/autonomous-ai-lakehouse/) · [Oracle Live AI Hub overview](https://blogs.oracle.com/autonomous-ai-database/oracle-live-ai-hub-ai-on-live-data-wherever-it-lives)

**Federation connectors.** With Live AI Hub, you can link to data in remote databases, in cloud storage, in external catalogs or in connected file systems or the local file system. You can also use Database Links to access objects on another database. In the lab I used SQL to register the Iceberg tables and a database link to read a restricted view in the source Oracle database. [Link Data](https://docs.oracle.com/en/cloud/paas/autonomous-database/data-studio-classic/link-data.html#GUID-991FD616-109B-4571-9F83-D4A9A4BB213E) · [Oracle managed database links](https://docs.oracle.com/en/cloud/paas/autonomous-database/serverless/adbsb/database-links-other-databases-oracle-managed.html) · [Query external data from cloud storage](https://docs.oracle.com/en/cloud/paas/autonomous-database/serverless/adbsb/query-external-data.html) · [Managed catalog federation](https://docs.oracle.com/en/cloud/paas/autonomous-database/data-studio-classic/catalog-manage.html)

**Open lakehouse.** Autonomous AI Lakehouse can read Parquet files and Iceberg tables in place. I pinned the benchmark inputs to fixed Iceberg snapshots and used a catalog-backed table to follow new commits in the freshness test. [Oracle Lakehouse guide](https://docs.oracle.com/en/cloud/paas/autonomous-database/serverless/adbsb/lake-lakehouse.html) · [Register the benchmark tables](../sql/01-source-setup.sql) · [Register the changing table](../sql/03a-catalog-events.sql)

**Data Lake Accelerator (DLA).** DLA can allocate extra compute to eligible scans of object storage. I would test it on a scan-heavy query and check that the execution used the workers before crediting any improvement. DLA was off for the Lake Cache comparison below. [Oracle DLA guide](https://docs.oracle.com/en/cloud/paas/autonomous-database/serverless/adbsb/data-lake-accelerator.html) · [Try the DLA check](../docs/user-guide.md#optional-data-lake-accelerator-check)

**Lake Cache.** Lake Cache stores frequently read external data in the database. I populated the cache before timing queries and checked the actual cache operators in SQL Monitor. Population time and storage are part of the cost of using it. [Oracle Lake Cache guide](https://docs.oracle.com/en/cloud/paas/autonomous-database/serverless/adbsb/improve-application-performance-with-lake-cache.html) · [Cache setup SQL](../sql/04-lake-cache.sql)

**AI and Select AI.** The platform supports AI Vector Search for tasks such as finding related documents. This lab uses Select AI to turn a question into SQL over an approved view of the federated data. I reviewed the generated SQL and ran the read with the user's existing access. [Select AI on federated data](https://docs.oracle.com/en/cloud/paas/autonomous-database/serverless/adbsb/select-ai-live-ai-hub.html) · [Try the sample prompts](../examples/select-ai.md)

## The lab

I used a synthetic transaction dataset with **1.01 billion fact rows in 92 Parquet files**, about **3.24 GB compressed**. An operational Oracle database held a smaller set of current records. I used Oracle Autonomous AI Lakehouse Live AI Hub to query the two sources and built an APEX app to run the tests and show the results.

![Iceberg Object Storage and an operational Oracle database feed Live AI Hub. APEX, ORDS, and Select AI appear in three boxes to the right.](../assets/lab-architecture.png)

*The lab architecture. Live AI Hub queries Iceberg and operational Oracle. APEX is the test app, ORDS serves the protected API, and Select AI generates SQL inside the Hub.*

## 1. Could I read both sources directly?

I mapped the Iceberg table as an external table and exposed a read-only operational view through a database link. I ran a small sample against each from the Hub. APEX returned ten rows from each source and recorded the reads. This gave me a quick way to check connectivity and access before moving on to joins and larger queries.

```sql
SELECT event_id, account_id, amount
FROM iceberg_events
FETCH FIRST 10 ROWS ONLY;
```

The snippets use generic names. [Oracle guide to Iceberg tables](https://docs.oracle.com/en/database/oracle/oracle-database/26/lkhse/Iceberg-Tables.html) · [Source setup SQL in this repo](../sql/01-source-setup.sql)

## 2. Did Lake Cache speed up the same queries?

I ran five equivalent analytical queries on the frozen Iceberg dataset and checked that Oracle returned the same results as the **Spark baseline (S2 cluster, 34 OCPUs including the driver)**. The Lakehouse Hub was configured with **136 ECPUs**, MEDIUM concurrency set to one, and DLA off. I recorded the first execution separately and compared the median of the next three executions per query. I used a Spark baseline from 14 November 2026 and a Lake Cache run from 18 November 2026.

![Median seconds for Spark and Lake Cache, respectively. Q01 45.20 and 21.68, Q02 39.51 and 9.06, Q03 40.30 and 41.79, Q04 33.05 and 8.02, Q05 38.37 and 8.07. Lake Cache was faster in four of five queries.](../assets/lake-cache-benchmark.png)

*Median elapsed time from three repeats per query on the same Iceberg snapshot. Cache population was timed separately.*

Lake Cache improved four queries. The daily-trend query went from **38.37 seconds on Spark to 8.07 seconds**, a **4.75×** speedup. The branch product-ranking query took **40.30 seconds on Spark and 41.79 seconds with Lake Cache**. SQL Monitor confirmed cache activity on all 20 executions in the cache configuration, including that slower query. The cache took about **14 minutes to populate** and reported **2.12 GB** of cached data. That setup time matters when deciding how often a workload has to repeat to justify the cache. [Lake Cache setup and monitoring](https://docs.oracle.com/en-us/iaas/autonomous-database-serverless/doc/improve-application-performance-with-lake-cache.html) · [Benchmark method in this repo](../benchmark/methodology.md) · [Per-query results in this repo](../benchmark/results.csv)

I also tested reading prepared materialized views. In a separate **Hub 128-ECPU** run, median reads were **0.76 to 0.84 seconds**, or **43.68× to 55.18×** faster than the recorded Spark medians for those same answers. Those figures time the read of a precomputed result. Building the five views took about **274 seconds** in total. I measured build and refresh work separately. [Materialized-view tests in this repo](../sql/08-prepared-result-mvs.sql)

## 3. Did the same join see new commits?

I used a smaller fixture to make changes easy to trace. One query joined Iceberg events to the current account segment in Oracle.

```sql
SELECT s.segment, COUNT(*) AS events, SUM(e.amount) AS amount
FROM iceberg_events e
JOIN account_segments@ops_link s ON s.account_id = e.account_id
WHERE e.account_id = :account_id
GROUP BY s.segment;
```

I appended one event to Iceberg and committed it. The same query moved from **two events totaling 100** to **three totaling 150**. Then I updated the segment in Oracle and committed it. The total stayed at **150**, and the segment changed from **Standard to Priority**. The two updates came through on subsequent executions of the direct federated query. [Apache Iceberg on atomic commits and snapshots](https://iceberg.apache.org/docs/latest/reliability/) · [Freshness checks in this repo](../sql/03-federated-freshness.sql)

![Before the changes, two events totaled 100 and the segment was Standard. After the Iceberg append, three events totaled 150 and the segment stayed Standard. After the Oracle commit, the total stayed 150 and the segment changed to Priority.](../assets/federated-freshness.png)

*The same federated query returned updated values after each source commit.*

I tested refresh and query rewrite in the same small lab. A day-two total stayed at **40** in the materialized view until a **2.29-second complete refresh** updated it to **90**. I then registered a validated text-match equivalence and compared the same Oracle SQL with rewrite disabled and enabled under `TRUSTED`. The executed plan switched from an Iceberg scan at **4.05 seconds** to a materialized-view scan at **0.44 seconds**. Both executions returned identical rows, a **9.21×** difference in query time for that pair. [Oracle materialized-view refresh](https://docs.oracle.com/en/database/oracle/oracle-database/26/arpls/DBMS_MVIEW.html) · [Oracle rewrite equivalence](https://docs.oracle.com/en/database/oracle/oracle-database/26/arpls/DBMS_ADVANCED_REWRITE.html)

![Two panels. A 2.29-second refresh updated the stored total from 40 to 90. The same SQL took 4.05 seconds scanning Iceberg and 0.44 seconds scanning the materialized view after rewrite, with matching rows and a measured 9.21× speedup.](../assets/mv-refresh-and-rewrite.png)

*Refresh updated the stored result. With rewrite enabled, the same SQL read the materialized view and returned matching rows.*

## 4. Could an application call the analysis securely?

I exposed a fixed, parameterized query through OAuth-protected Oracle REST Data Services (ORDS). The first request submitted the job and returned an ID. The second retrieved its status and results. In the app, I could see the state change and then inspect the returned group. The request carried filters such as region and product category. The server held the OAuth credentials and chose the query.

```http
POST /portfolio/runs
GET  /portfolio/runs/{run-id}
```

[ORDS OAuth guide](https://docs.oracle.com/en/database/oracle/oracle-rest-data-services/26.2/orddg/developing-REST-applications.html) · [Request and response examples in this repo](../api/portfolio.http)

![APEX results show a succeeded protected API run with its run ID and one returned group for the APAC region, Cards category, and HIGH customer tier.](../assets/protected-api-run.png)

*A completed APEX run of the protected ORDS endpoint. The run ID ties the status to the returned APAC Cards group.*

## 5. Did the result change with the role?

I ran the same request as an Analyst and as a Manager. The Analyst saw **2,500 US-only rows**. The Manager saw **10,000 rows across four countries**. The governed views masked email and card fields for both roles. I also checked that the direct database role could not query the raw customer view. Seeing the two results side by side made the data policy easy to check. [Governed view examples in this repo](../sql/05-governed-views.sql)

![Paired APEX results. The Analyst sample contains only US rows, and the Manager sample includes US, India, Singapore and the UK. Email and card fields are masked in both samples.](../assets/analyst-and-manager-results.png)

*The Analyst could see 2,500 US customers. The Manager could see 10,000 customers across four countries. The samples show masking for both roles.*

## 6. Could I ask a question in plain language?

I entered “How many customers are in each country?” Select AI generated SQL against an approved view that joins operational records to the lake dimension. The app displayed the SQL for review and ran an allowed read-only statement under the user's access scope. The Manager result below contains four country totals of 2,500 each. The same access rules govern the natural-language path and the direct SQL path. [Oracle Select AI guide](https://docs.oracle.com/en/cloud/paas/autonomous-database/serverless/adbsb/select-ai-about.html) · [Prompt and generated SQL examples in this repo](../examples/select-ai.md)

![APEX capture of a governed query result with four country totals of 2,500 customers each](../assets/governed-ai-result.png)

*The reviewed Select AI query returned four country totals under the Manager role. Each total covers 2,500 synthetic customers.*

## How I would size the next workload

I would start by measuring direct reads with realistic filters and concurrent users. Query plans tell me what gets scanned, where time goes, and whether adding compute addresses the slow part. For repeated queries, I would measure how much data the cache needs and how long it takes to refresh. For a large external scan, I would test **32, 64, and 128 DLA ECPUs** in steps, hold the query and Hub size steady, and check runtime worker evidence as well as elapsed time. [Oracle MEDIUM service concurrency](https://docs.oracle.com/en-us/iaas/autonomous-database-serverless/doc/service--concurrency-limit-change.html) · [Oracle Data Lake Accelerator](https://docs.oracle.com/en/cloud/paas/autonomous-database/serverless/adbsb/data-lake-accelerator.html)

> **Sample sizing questionnaire**
>
> 1. What p95 latency and throughput must the workload meet at peak?
> 2. How many queries run concurrently across dashboards, APIs, and AI-assisted requests?
> 3. How many bytes do typical and heavy queries read after applying filters and pruning?
> 4. Which tables, partitions, or query answers are reused, and how often?
> 5. How fresh must those answers be, and what refresh window is acceptable?
> 6. What is the budget per workload, including compute, cache storage, and refresh work?

I would use those answers to test one lever at a time. I would size **Hub compute** for the joins, aggregations, and concurrency it actually handles. I would size **Lake Cache** for the frequently read data and the cost of maintaining it. I would increase **DLA** where scan time dominates, then compare latency and cost per completed workload. I would consider an **MV** for stable questions with a refresh schedule that fits the business.

## What I took away

For each result, I want to be able to answer three questions. Where did it come from? How current was it? What work did I do before I started the timer? I would carry those questions into the next test and put the answers beside the chart. They help me decide where to spend compute and where to spend time on preparation.

**Companion materials**

[Walkthrough and captions](../media/README.md) · [Repository quickstart](../README.md) · [Step-by-step lab guide](user-guide.md) · [Spark benchmark notebook](../notebooks/spark-benchmark.ipynb)

## References

- [Oracle Autonomous AI Lakehouse documentation](https://docs.oracle.com/en-us/iaas/autonomous-database-serverless/doc/lake-lakehouse.html)
- [Apache Iceberg table specification](https://iceberg.apache.org/spec/)
- [Oracle AI Data Gateway for Select AI](https://docs.oracle.com/en-us/iaas/autonomous-database-serverless/doc/select-ai-dblinks.html)
