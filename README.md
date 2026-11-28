# Live AI Hub federation lab

[![Code license MIT](https://img.shields.io/badge/code-MIT-2b7a55)](LICENSE)
[![Spark 3.5 and Iceberg](https://img.shields.io/badge/Spark%203.5-Apache%20Iceberg-266476)](notebooks/spark-benchmark.ipynb)
[![Oracle 26ai lab](https://img.shields.io/badge/Oracle-26ai%20lab-b94432)](docs/user-guide.md)
[![Spark SQL smoke passed](https://img.shields.io/badge/Spark%20SQL-smoke%20passed-2b7a55)](docs/validation.md)

![Two independent data sources connected to one query hub](assets/cover.png)

**Query Iceberg history and current operational records from one place.** This companion lab provides a walkthrough of the six experiments in [What I learned testing live data federation](docs/article.md) using synthetic data.

[Start the lab](docs/user-guide.md) · [Find an exercise by feature](docs/user-guide.md#where-the-hub-features-show-up) · [Open the Spark notebook](notebooks/spark-benchmark.ipynb) · [Watch the walkthrough](media/README.md) · [Inspect the benchmark](benchmark/methodology.md)

| Experiment | What to try |
|---|---|
| 1. Source access | Map Iceberg tables and sample a separate Oracle database through a restricted link. |
| 2. Lake acceleration | Run five shared analytical queries. Time direct reads, Lake Cache, and prepared MV reads. Try the [optional DLA check](docs/user-guide.md#optional-data-lake-accelerator-check). |
| 3. Committed changes | Re-run one join after an Iceberg append and an Oracle commit. Refresh a small MV and compare executed plans with rewrite enabled. |
| 4. Protected API | Submit a fixed portfolio query and retrieve the result by its run ID with the OAuth [request examples](api/portfolio.http). |
| 5. Governance | Compare country scope, counts, and masked fields using the two [role-specific views](sql/05-governed-views.sql). |
| 6. Select AI | Try a [sample prompt](examples/select-ai.md), review the generated SQL, and execute with the same restricted role. |

## What the recorded test showed

Four of five queries ran faster on Hub136 with a populated Lake Cache than on the recorded **Spark baseline (S2 cluster, 34 OCPUs including the driver)**. The daily trend query went from **38.37 s to 8.07 s**, a **4.75×** ratio. Q03 took **40.30 s on Spark and 41.79 s with Lake Cache**. The frozen dataset held **1.01 billion synthetic fact rows**.

[Per-query results](benchmark/results.csv) · [Observations](benchmark/observations.csv) · [Sanitized cache operator evidence](benchmark/native-cache-operators.csv)

## Start small

Use the 92,000-row local fixture first. The [user guide](docs/user-guide.md) covers the Java and Python setup, the cloud-only exercises, and the steps for recording a comparison in your own environment.

Original lab code is MIT licensed. See [LICENSE](LICENSE), [credits](NOTICE.md), and [citation metadata](CITATION.cff).
