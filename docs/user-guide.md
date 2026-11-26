# Reproduce the six experiments

Begin with the local Spark lab. The Oracle exercises require access to your own Autonomous AI Lakehouse and operational databases, storage, and the appropriate service features. Use dedicated lab schemas `HUB_LAB` and `OPS_LAB` and a read-only source account `OPS_LAB_READER`. Get your administrator to provision those accounts and the named demo roles. Use the supported privileges and credentials for your Oracle release.

## Where the Hub features show up

| Capability | What to run | What to check |
|---|---|---|
| Federation connectors | [External table and database link setup](#2-read-the-lake-and-operational-database) | The lake sample reads Iceberg and the operational sample reads a restricted view through the Oracle link. |
| Open lakehouse | [Iceberg generation and snapshot manifest](#1-run-the-local-iceberg-lab) and [catalog-backed freshness query](#4-follow-new-commits-and-verify-refresh-and-rewrite) | The benchmark keeps five input snapshots fixed. The changing fixture sees a new Iceberg snapshot and a committed Oracle update. |
| Data Lake Accelerator | [Optional DLA check](#optional-data-lake-accelerator-check) | Compare matched uncached scans and look for evidence that DLA workers handled the scan. |
| Lake Cache | [Populate and time the cache](#3-compare-direct-reads-and-acceleration) | Check the exact executed cache operator and matching rows. Account for population time and storage. |
| Select AI | [Configure the profile and try a prompt](#6-generate-and-review-governed-sql) | Review the generated SQL and run it with the same role and governed view. |

## 1. Run the local Iceberg lab

Install Python 3.11 or 3.12 and JDK 17. Ensure `JAVA_HOME` points to JDK 17. Maven access lets Spark resolve the pinned Iceberg runtime. For an offline Spark installation, set `ICEBERG_SPARK_JAR` to a locally approved copy of Spark 3.5 / Scala 2.12 Iceberg runtime 1.10.0. [Spark installation](https://spark.apache.org/docs/3.5.5/api/python/getting_started/install.html) · [Iceberg Spark configuration](https://iceberg.apache.org/docs/1.10.0/spark-configuration/)

From the repository root:

```sh
python3 -m venv .venv
. .venv/bin/activate
python -m pip install -r requirements.txt
export SPARK_LOCAL_IP=127.0.0.1
python scripts/spark_lab.py generate
python scripts/spark_lab.py benchmark --repeats 3
```

The generator creates 92,000 facts, four dimensions, and a two-event freshness fixture under `.work/warehouse`. The manifest reports each Iceberg snapshot and Parquet file metadata. The benchmark binds all five inputs to the saved snapshots, runs one first entry and three repeats, and saves observations and executed plans under `.work`. Pick a new warehouse and output paths to generate another dataset.

For the interactive version, run `jupyter lab` and open [the Spark notebook](../notebooks/spark-benchmark.ipynb). It uses its own warehouse. To test just the generator schema and five analytics SQLs on local Spark without the Iceberg runtime, run `python scripts/spark_smoke.py`. This smaller Parquet test uses the same row-forming logic.

### Extend to your Object Storage warehouse

On an OCI-compatible Spark cluster, configure its supported Object Storage connector, Java, Spark and Iceberg. Use a new warehouse prefix whose metadata and Parquet URIs can be read by the Hub. Generate on that cluster. A local warehouse embeds local paths in its metadata, so generate directly in the target catalog wherever possible.

```sh
python scripts/spark_lab.py --master '<configured Spark master>' \
  --warehouse '<your compatible OCI warehouse URI>' generate \
  --rows 92000 --customers 1000 --partitions 4 --manifest .work/oci-manifest.json
```

For a scale run, choose `--rows 1010000000 --customers 10000` and tune partitions to your cluster. The resulting metadata and file layout are new. Record their values. Use the Iceberg catalog and Object Storage to retrieve each exact **current metadata JSON** object URI for the five benchmark tables after initial inserts. Check it resolves the same snapshot as the Spark manifest. For a Spark benchmark over this warehouse, pass `--manifest .work/oci-manifest.json --output .work/oci-spark-observations.json`. [OCI Iceberg table registrations](https://docs.oracle.com/en-us/iaas/autonomous-database-serverless/doc/dbms-cloud-subprograms.html)

## 2. Read the lake and operational database

1. As `OPS_LAB`, run [00-operational-source.sql](../sql/00-operational-source.sql) in SQLcl and enter the generator's customer count. It creates the account fixture and grants the reader only the required columns.
2. Create the supported Object Storage credential `LAB_LAKE_CRED` and the separate read-only source credential `LAB_OPS_CRED` in `HUB_LAB`. Use a protected input mechanism for secret material. Set up outbound HTTPS access and network connectivity to the operational service.
3. In SQLcl as `HUB_LAB`, run [01-source-setup.sql](../sql/01-source-setup.sql) with the five frozen metadata URIs. Check the external-table catalog and sample rows.
4. Run [00b-operational-link.sql](../sql/00b-operational-link.sql) for the private TLS source path. Use the documented wallet or public endpoint variant when applicable. Confirm the second sample returns the expected IDs and country codes. [Autonomous database links](https://docs.oracle.com/en-us/iaas/autonomous-database-serverless/doc/autonomous-database-links.html)

Data Studio's Link Data is a graphical way to connect supported databases and cloud stores. This lab uses SQLcl for the links so you can see the warehouse, snapshot, and source account that each object references. [Data Studio Link Data](https://docs.oracle.com/en/cloud/paas/autonomous-database/data-studio-classic/link-data.html) · [Link a database](https://docs.oracle.com/en-us/iaas/autonomous-database-serverless/doc/link-to-database.html) · [Link cloud storage](https://docs.oracle.com/en/cloud/paas/autonomous-database/data-studio-classic/link-to-cloud.html)

## 3. Compare direct reads and acceleration

1. Keep DLA and Lake Cache off for the direct control. Connect as `HUB_LAB` to MEDIUM and run [07-run-benchmark.sql](../sql/07-run-benchmark.sql). The default uses the five shared SQL files and SQLcl elapsed times. Save the result rows and timings with the measurement boundary.
2. Check storage quota, then use LOW to create, populate and validate the five caches with [04-lake-cache.sql](../sql/04-lake-cache.sql). Time the preparation separately and keep one inventory for the five cache objects.
3. Return to MEDIUM and keep the same query files, snapshot, resource rule, and concurrency. Retain first-entry and three subsequent executions per query. Request `/*+ MONITOR */` and obtain [the native report for the exact execution](../sql/07b-sql-monitor.sql). Confirm the fact cache operator has activity. For every trial, compare the actual result values against the Spark output.
4. For prepared answers, run [08-prepared-result-mvs.sql](../sql/08-prepared-result-mvs.sql) once. Time `SELECT * FROM lab_mv_q01` and each of the other four views through complete fetch. Compare after sorting their output by the same keys as the shared SQL. Capture build and refresh wall times separately.

See [methodology](../benchmark/methodology.md) for the original test shapes, repeat counts and result checks.

### Optional Data Lake Accelerator check

1. Pick an external scan with enough work to test offload. Record a DLA-off run with the Lake Cache disabled. Keep the source snapshot, SQL, Hub compute, service, and concurrency fixed for the comparison.
2. In the Hub's **Tool configuration**, enable DLA and choose the ECPU count to test. Run the same query and record the requested capacity, first execution, repeats, and result parity. Default automatic engagement depends on the scan, so an enabled configuration can still run a query on the Hub.
3. Capture the [SQL Monitor report for the exact run](../sql/07b-sql-monitor.sql). Check runtime evidence of DLA allocation and scan participation before attributing a change in timing to DLA. Record gaps in the evidence. Restore the lab's original DLA setting afterward.

The published Lake Cache timings used DLA off. [Oracle DLA setup and engagement](https://docs.oracle.com/en/cloud/paas/autonomous-database/serverless/adbsb/data-lake-accelerator.html) · [Benchmark context](../benchmark/run-context.json)

## 4. Follow new commits and verify refresh and rewrite

1. Use the changing `bench.iceberg_events` table in the Hadoop catalog. As `HUB_LAB`, run [03a-catalog-events.sql](../sql/03a-catalog-events.sql) with the OCI warehouse prefix. Its catalog binding allows later commits to become visible. Keep the separate benchmark facts on pinned metadata.
2. Run [03-federated-freshness.sql](../sql/03-federated-freshness.sql). Expect `STANDARD, 2, 100`. Verify actual remote and external operators. In the same schema, build the baseline [daily MV](../sql/02-materialized-views.sql). Its day-two total is 40.
3. Append the third event with the Spark command below, using the same catalog and warehouse. Compare the command’s snapshot readback before and after. The generator rejects a duplicate append.

   ```sh
   python scripts/spark_lab.py --master '<configured Spark master>' \
     --warehouse '<same OCI warehouse URI>' append-event
   ```

4. Re-run the federated SQL in a fresh Hub session and verify `STANDARD, 3, 150`. In `OPS_LAB`, run [03b-commit-source-change.sql](../sql/03b-commit-source-change.sql). Execute the same federated SQL again. Expect `PRIORITY, 3, 150`.
5. Query `LAB_DAILY_MV` before refresh to see 40 for day two. Confirm the catalog-backed external query sees 90. Run [02b-refresh-mv.sql](../sql/02b-refresh-mv.sql) and verify the stored result changes to 90.
6. In a dedicated session with administrator-approved `DBMS_ADVANCED_REWRITE` access, run [02c-rewrite-proof.sql](../sql/02c-rewrite-proof.sql). Verify the same actual rows with rewrite off and with the validated equivalence active under TRUSTED. Confirm the access path changes from external to `LAB_DAILY_MV`. The script drops that one equivalence at the end. If interrupted, disable rewrite in the session and remove the lab-owned equivalence before further source writes.

[Saved freshness and rewrite results](../benchmark/freshness-rewrite.json) · [Oracle rewrite equivalence](https://docs.oracle.com/en/database/oracle/oracle-database/26/arpls/DBMS_ADVANCED_REWRITE.html)

## 5. Exercise the API and governed roles

1. In `HUB_LAB`, create the role-specific views with [05-governed-views.sql](../sql/05-governed-views.sql). The predefined roles `LAB_MANAGER_R` and `LAB_ANALYST_R` need authorized source and Hub view access. For evaluating the policy, sign in as distinct lab users assigned one role each.
2. From each user, group their authorized view by country and inspect a bounded sample of email and card labels. With 1,000 customers assigned evenly, expect 250 US customers for Analyst and 1,000 across four countries for Manager. Confirm raw operational and unassigned Hub views are denied.
3. Use [the protected API contract](../api/README.md) to wire fixed query handlers to your ORDS service. Try [the requests](../api/portfolio.http) against that deployment. Check the OAuth challenge, run ID, stable replay, role scope, and returned result.

## 6. Generate and review governed SQL

The Select AI profile exposes only the role's approved view to SQL generation. The view joins operational records to the external Iceberg dimension. Its grants govern what the executing user can read. [Use Live AI Hub for Select AI](https://docs.oracle.com/en/cloud/paas/autonomous-database/serverless/adbsb/select-ai-live-ai-hub.html)

1. Configure a supported Select AI provider for the restricted lab users. Apply the minimum environment-specific IAM permissions, object access, and approved model configuration.
2. As each user run [06-select-ai-profile.sql](../sql/06-select-ai-profile.sql), selecting the view already granted to that role.
3. Try [the prompts and expected shapes](../examples/select-ai.md). Use `showsql` for review before execution. Run approved read-only statements as the same user and compare with the known profile outputs.

## Finish

Save your result receipts, plans, and row-value checks. Close your SQL and notebook sessions. Reconcile transient cache or rewrite objects and stop cloud resources under your own lab policy. Keep release-ready output free of connection metadata and credentials.
