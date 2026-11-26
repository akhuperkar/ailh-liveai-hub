# Validation of this review package

| Check | Result |
|---|---|
| Historical observation reconciliation | 55 timings, five query summaries, and 20 exact native fact-cache operator records checked. |
| Local Spark SQL smoke | Passed on upstream Spark 3.5.5 and JDK 17 with the 92,000-row typed fixture persisted as Parquet. Q01 through Q05 returned 9, 27, 36, 60 and 9 rows. |
| Spark notebook | Notebook structure and all Python cells checked. Iceberg catalog execution requires the separately installed Apache Iceberg Spark runtime. The matching JAR download was blocked by the browser in the review environment. |
| Oracle exercise scripts | Adapted from the recorded lab. A fresh run of the public templates requires an authorized Oracle environment, role and storage setup. Historical measurements and plans are included as sanitized extracts. |
| Protected API and Select AI | Examples use placeholders and depend on the reader's configured service, access policies, and provider. |

Run `python3 benchmark/summarize.py --check` to reconcile the recorded timing table. With Python and Spark installed, run `python scripts/spark_smoke.py` for the bounded Spark SQL control.
